import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/filter_models.dart';
import '../utils/error_handler.dart';

/// Service for managing search filter presets
class SearchPresetService {
  static const String _presetsKey = 'search_presets';
  final Uuid _uuid = const Uuid();

  /// Save a new search preset
  Future<SearchPreset> savePreset({
    required String name,
    required String entityType,
    required Map<String, dynamic> filterData,
  }) async {
    return await ErrorHandler.handleAsync<SearchPreset>(() async {
      final preset = SearchPreset(
        id: _uuid.v4(),
        name: name,
        entityType: entityType,
        filterData: filterData,
        createdAt: DateTime.now(),
      );

      final presets = await getPresets(entityType);
      presets.add(preset);
      await _savePresets(presets);

      return preset;
    }, context: 'Failed to save search preset');
  }

  /// Get all presets for an entity type
  Future<List<SearchPreset>> getPresets(String entityType) async {
    return await ErrorHandler.handleAsync<List<SearchPreset>>(() async {
      final prefs = await SharedPreferences.getInstance();
      final presetsJson = prefs.getString(_presetsKey);

      if (presetsJson == null) {
        return [];
      }

      final List<dynamic> presetsList =
          jsonDecode(presetsJson) as List<dynamic>;
      final allPresets = presetsList
          .map((json) => SearchPreset.fromJson(json as Map<String, dynamic>))
          .toList();

      // Filter by entity type
      return allPresets
          .where((preset) => preset.entityType == entityType)
          .toList();
    }, context: 'Failed to load search presets');
  }

  /// Get all presets (across all entity types)
  Future<List<SearchPreset>> getAllPresets() async {
    return await ErrorHandler.handleAsync<List<SearchPreset>>(() async {
      final prefs = await SharedPreferences.getInstance();
      final presetsJson = prefs.getString(_presetsKey);

      if (presetsJson == null) {
        return [];
      }

      final List<dynamic> presetsList =
          jsonDecode(presetsJson) as List<dynamic>;
      return presetsList
          .map((json) => SearchPreset.fromJson(json as Map<String, dynamic>))
          .toList();
    }, context: 'Failed to load all search presets');
  }

  /// Delete a preset by ID
  Future<void> deletePreset(String presetId) async {
    return await ErrorHandler.handleAsync<void>(() async {
      final allPresets = await getAllPresets();
      allPresets.removeWhere((preset) => preset.id == presetId);
      await _savePresets(allPresets);
    }, context: 'Failed to delete search preset');
  }

  /// Update a preset
  Future<SearchPreset> updatePreset({
    required String presetId,
    String? name,
    Map<String, dynamic>? filterData,
  }) async {
    return await ErrorHandler.handleAsync<SearchPreset>(() async {
      final allPresets = await getAllPresets();
      final index = allPresets.indexWhere((preset) => preset.id == presetId);

      if (index == -1) {
        throw Exception('Preset not found');
      }

      final oldPreset = allPresets[index];
      final updatedPreset = SearchPreset(
        id: oldPreset.id,
        name: name ?? oldPreset.name,
        entityType: oldPreset.entityType,
        filterData: filterData ?? oldPreset.filterData,
        createdAt: oldPreset.createdAt,
      );

      allPresets[index] = updatedPreset;
      await _savePresets(allPresets);

      return updatedPreset;
    }, context: 'Failed to update search preset');
  }

  /// Clear all presets
  Future<void> clearAllPresets() async {
    return await ErrorHandler.handleAsync<void>(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_presetsKey);
    }, context: 'Failed to clear search presets');
  }

  /// Clear presets for a specific entity type
  Future<void> clearPresetsForEntity(String entityType) async {
    return await ErrorHandler.handleAsync<void>(() async {
      final allPresets = await getAllPresets();
      final filteredPresets = allPresets
          .where((preset) => preset.entityType != entityType)
          .toList();
      await _savePresets(filteredPresets);
    }, context: 'Failed to clear presets for entity type');
  }

  /// Save presets to SharedPreferences
  Future<void> _savePresets(List<SearchPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    final presetsJson = jsonEncode(presets.map((p) => p.toJson()).toList());
    await prefs.setString(_presetsKey, presetsJson);
  }

  /// Load a preset and convert to appropriate filter criteria
  ItemFilterCriteria? loadItemFilterCriteria(SearchPreset preset) {
    if (preset.entityType != 'items') return null;
    try {
      return ItemFilterCriteria.fromJson(preset.filterData);
    } catch (e) {
      return null;
    }
  }

  QuoteFilterCriteria? loadQuoteFilterCriteria(SearchPreset preset) {
    if (preset.entityType != 'quotes') return null;
    try {
      return QuoteFilterCriteria.fromJson(preset.filterData);
    } catch (e) {
      return null;
    }
  }

  ClientFilterCriteria? loadClientFilterCriteria(SearchPreset preset) {
    if (preset.entityType != 'clients') return null;
    try {
      return ClientFilterCriteria.fromJson(preset.filterData);
    } catch (e) {
      return null;
    }
  }
}
