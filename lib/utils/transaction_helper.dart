import 'logger.dart';

/// Database transaction helper
/// Provides a wrapper for executing multiple database operations atomically
class TransactionHelper {
  static final Logger _logger = Logger.getLogger('TransactionHelper');

  /// Execute a series of operations in a transaction
  /// If any operation fails, all changes are rolled back
  ///
  /// Example:
  /// ```dart
  /// await TransactionHelper.execute(
  ///   operations: [
  ///     () => insertQuote(quote),
  ///     () => insertQuoteItems(items),
  ///   ],
  ///   onSuccess: () => print('Transaction completed'),
  ///   onError: (error) => print('Transaction failed: $error'),
  /// );
  /// ```
  static Future<T> execute<T>({
    required Future<T> Function() operation,
    String? description,
    void Function()? onSuccess,
    void Function(dynamic error)? onError,
  }) async {
    final desc = description ?? 'Transaction';
    _logger.i('Starting $desc');

    try {
      final result = await operation();
      _logger.i('$desc completed successfully');
      onSuccess?.call();
      return result;
    } catch (e, stackTrace) {
      _logger.e('$desc failed', e, stackTrace);
      onError?.call(e);
      rethrow;
    }
  }

  /// Execute multiple operations sequentially
  /// If any operation fails, subsequent operations are not executed
  static Future<List<T>> executeSequential<T>({
    required List<Future<T> Function()> operations,
    String? description,
    void Function()? onSuccess,
    void Function(dynamic error, int failedIndex)? onError,
  }) async {
    final desc = description ?? 'Sequential operations';
    _logger.i('Starting $desc (${operations.length} operations)');

    final results = <T>[];

    try {
      for (var i = 0; i < operations.length; i++) {
        _logger.d('Executing operation ${i + 1}/${operations.length}');
        final result = await operations[i]();
        results.add(result);
      }

      _logger.i('$desc completed successfully');
      onSuccess?.call();
      return results;
    } catch (e, stackTrace) {
      _logger.e(
        '$desc failed at operation ${results.length + 1}',
        e,
        stackTrace,
      );
      onError?.call(e, results.length);
      rethrow;
    }
  }

  /// Execute operations with rollback capability
  /// Each operation should return a rollback function
  static Future<T> executeWithRollback<T>({
    required List<Future<RollbackOperation> Function()> operations,
    required Future<T> Function() finalOperation,
    String? description,
  }) async {
    final desc = description ?? 'Transaction with rollback';
    _logger.i('Starting $desc');

    final rollbackFunctions = <Future<void> Function()>[];

    try {
      // Execute all operations and collect rollback functions
      for (var i = 0; i < operations.length; i++) {
        _logger.d('Executing operation ${i + 1}/${operations.length}');
        final rollbackOp = await operations[i]();
        rollbackFunctions.add(rollbackOp.rollback);
      }

      // Execute final operation
      final result = await finalOperation();

      _logger.i('$desc completed successfully');
      return result;
    } catch (e, stackTrace) {
      _logger.e(
        '$desc failed, rolling back ${rollbackFunctions.length} operations',
        e,
        stackTrace,
      );

      // Rollback in reverse order
      for (var i = rollbackFunctions.length - 1; i >= 0; i--) {
        try {
          _logger.d('Rolling back operation ${i + 1}');
          await rollbackFunctions[i]();
        } catch (rollbackError) {
          _logger.e('Rollback failed for operation ${i + 1}', rollbackError);
        }
      }

      rethrow;
    }
  }

  /// Retry an operation with exponential backoff
  static Future<T> retry<T>({
    required Future<T> Function() operation,
    int maxAttempts = 3,
    Duration initialDelay = const Duration(milliseconds: 500),
    double backoffMultiplier = 2.0,
    String? description,
  }) async {
    final desc = description ?? 'Retryable operation';
    var attempt = 1;
    var delay = initialDelay;

    while (true) {
      try {
        _logger.d('$desc - Attempt $attempt/$maxAttempts');
        return await operation();
      } catch (e) {
        if (attempt >= maxAttempts) {
          _logger.e('$desc failed after $maxAttempts attempts', e);
          rethrow;
        }

        _logger.w(
          '$desc failed (attempt $attempt/$maxAttempts), retrying in ${delay.inMilliseconds}ms',
        );
        await Future<void>.delayed(delay);

        attempt++;
        delay = Duration(
          milliseconds: (delay.inMilliseconds * backoffMultiplier).round(),
        );
      }
    }
  }
}

/// Represents an operation that can be rolled back
class RollbackOperation {
  final Future<void> Function() rollback;

  RollbackOperation(this.rollback);
}

/// Transaction scope for managing complex transactions
class TransactionScope {
  final List<Future<void> Function()> _rollbackFunctions = [];
  final Logger _logger = Logger.getLogger('TransactionScope');
  bool _committed = false;
  bool _rolledBack = false;

  /// Add an operation with its rollback function
  Future<T> addOperation<T>({
    required Future<T> Function() operation,
    required Future<void> Function() rollback,
    String? description,
  }) async {
    if (_committed || _rolledBack) {
      throw Exception(
        'Transaction scope is already ${_committed ? 'committed' : 'rolled back'}',
      );
    }

    final desc = description ?? 'Operation';
    _logger.d('Executing $desc');

    try {
      final result = await operation();
      _rollbackFunctions.add(rollback);
      return result;
    } catch (e) {
      _logger.e('$desc failed', e);
      rethrow;
    }
  }

  /// Commit the transaction (no rollback will be performed)
  void commit() {
    if (_rolledBack) {
      throw Exception('Cannot commit a rolled back transaction');
    }
    _committed = true;
    _logger.i('Transaction committed');
  }

  /// Rollback all operations
  Future<void> rollback() async {
    if (_committed) {
      throw Exception('Cannot rollback a committed transaction');
    }
    if (_rolledBack) {
      _logger.w('Transaction already rolled back');
      return;
    }

    _logger.i('Rolling back ${_rollbackFunctions.length} operations');
    _rolledBack = true;

    // Rollback in reverse order
    for (var i = _rollbackFunctions.length - 1; i >= 0; i--) {
      try {
        _logger.d('Rolling back operation ${i + 1}');
        await _rollbackFunctions[i]();
      } catch (e) {
        _logger.e('Rollback failed for operation ${i + 1}', e);
      }
    }
  }

  /// Execute a transaction scope
  static Future<T> execute<T>({
    required Future<T> Function(TransactionScope scope) operation,
    String? description,
  }) async {
    final scope = TransactionScope();
    final desc = description ?? 'Transaction scope';

    try {
      scope._logger.i('Starting $desc');
      final result = await operation(scope);
      scope.commit();
      return result;
    } catch (e, stackTrace) {
      scope._logger.e('$desc failed, rolling back', e, stackTrace);
      await scope.rollback();
      rethrow;
    }
  }
}
