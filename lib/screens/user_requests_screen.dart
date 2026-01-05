import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_request_model.dart';
import '../services/user_request_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../widgets/custom_card.dart';
import '../widgets/loading_indicator.dart';
import '../services/realtime_service.dart';

class UserRequestsScreen extends StatefulWidget {
  const UserRequestsScreen({super.key});

  @override
  State<UserRequestsScreen> createState() => _UserRequestsScreenState();
}

class _UserRequestsScreenState extends State<UserRequestsScreen>
    with SingleTickerProviderStateMixin {
  final RealtimeService _realtime = RealtimeService();
  bool _isLoading = true;
  String? _errorMessage;
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initRealtime();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  List<UserRequestModel> _filterByStatus(
    List<UserRequestModel> requests,
    String status,
  ) =>
      requests.where((r) => r.status == status).toList();

  Future<void> _initRealtime() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _realtime.initialize();

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Error loading requests: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _approveRequest(String requestId) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final userRequestService = Provider.of<UserRequestService>(
        context,
        listen: false,
      );
      await userRequestService.approveUserRequest(requestId);
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showSuccessSnackbar(
          context,
          'User request approved successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        Helpers.showErrorSnackbar(
          context,
          'Error approving request: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _rejectRequest(String requestId) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final userRequestService = Provider.of<UserRequestService>(
        context,
        listen: false,
      );
      await userRequestService.rejectUserRequest(requestId);
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        Helpers.showInfoSnackbar(context, 'User request rejected');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        Helpers.showErrorSnackbar(
          context,
          'Error rejecting request: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ensure TabController is initialized
    _tabController ??= TabController(length: 3, vsync: this);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _realtime.userRequestsStream(),
      builder: (context, snapshot) {
        final maps = snapshot.data ?? const [];
        final requests = maps
            .map((m) => UserRequestModel.fromMap(m, m['id'] as String))
            .toList();
        final pending = _filterByStatus(requests, 'pending');
        final approved = _filterByStatus(requests, 'approved');
        final rejected = _filterByStatus(requests, 'rejected');
        return Scaffold(
          appBar: AppBar(
            title: const Text('User Access Requests'),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _initRealtime,
                tooltip: 'Refresh',
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              tabs: [
                Tab(
                  icon: const Icon(Icons.pending_actions),
                  text: 'Pending (${pending.length})',
                ),
                Tab(
                  icon: const Icon(Icons.check_circle),
                  text: 'Approved (${approved.length})',
                ),
                Tab(
                  icon: const Icon(Icons.cancel),
                  text: 'Rejected (${rejected.length})',
                ),
              ],
            ),
          ),
          body: _isLoading
              ? const LoadingIndicator(message: 'Loading requests...')
              : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: AppConstants.errorColor,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: AppConstants.errorColor,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: _initRealtime,
                        child: const Text('Try Again'),
                      ),
                    ],
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildRequestList(pending, 'pending'),
                    _buildRequestList(approved, 'approved'),
                    _buildRequestList(rejected, 'rejected'),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildRequestList(List<UserRequestModel> requests, String status) {
    if (requests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              status == 'pending'
                  ? Icons.pending_actions_outlined
                  : status == 'approved'
                  ? Icons.check_circle_outline
                  : Icons.cancel_outlined,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'No $status requests',
              style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        return CustomCard(
          margin: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          request.fullName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.email,
                              size: 18,
                              color: AppConstants.primaryColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                request.email,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (request.phone.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                Icons.phone,
                                size: 18,
                                color: AppConstants.primaryColor,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                request.phone,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  _buildStatusBadge(request.status),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.access_time,
                    size: 14,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Requested: ${Helpers.formatDateTime(request.requestDate)}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              if (request.status != 'pending' &&
                  request.actionedAt != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      request.status == 'approved'
                          ? Icons.check_circle
                          : Icons.cancel,
                      size: 14,
                      color: request.status == 'approved'
                          ? AppConstants.successColor
                          : AppConstants.errorColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Actioned: ${Helpers.formatDateTime(request.actionedAt!)}',
                      style: TextStyle(
                        color: request.status == 'approved'
                            ? AppConstants.successColor
                            : AppConstants.errorColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              if (request.status == 'pending')
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _rejectRequest(request.id),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.errorColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text(
                        'Reject',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: () => _approveRequest(request.id),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.successColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text(
                        'Approve',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    Color backgroundColor;
    String text;

    switch (status) {
      case 'pending':
        backgroundColor = Colors.orange;
        text = 'Pending';
        break;
      case 'approved':
        backgroundColor = AppConstants.successColor;
        text = 'Approved';
        break;
      case 'rejected':
        backgroundColor = AppConstants.errorColor;
        text = 'Rejected';
        break;
      default:
        backgroundColor = Colors.grey;
        text = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 13,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
