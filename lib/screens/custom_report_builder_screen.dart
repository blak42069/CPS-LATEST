import 'package:flutter/material.dart';
import '../models/custom_report_model.dart';
import '../services/custom_reports_service.dart';
import '../utils/helpers.dart';
import '../utils/constants.dart';

class CustomReportBuilderScreen extends StatefulWidget {
  final CustomReportModel? report;

  const CustomReportBuilderScreen({super.key, this.report});

  @override
  State<CustomReportBuilderScreen> createState() =>
      _CustomReportBuilderScreenState();
}

class _CustomReportBuilderScreenState extends State<CustomReportBuilderScreen> {
  final _formKey = GlobalKey<FormState>();
  final CustomReportsService _service = CustomReportsService();

  late TextEditingController _nameController;
  late TextEditingController _descriptionController;

  String _dataSource = 'quotes';
  List<ReportField> _selectedFields = [];
  List<ReportFilter> _filters = [];
  String? _groupBy;
  List<ReportAggregation> _aggregations = [];
  ReportOrderBy? _orderBy;
  int? _limit;
  bool _isShared = false;
  bool _isLoading = false;

  List<ReportDataSource> _availableDataSources = [];
  List<ReportFieldDefinition> _availableFields = [];

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.report?.name ?? '');
    _descriptionController = TextEditingController(
      text: widget.report?.description ?? '',
    );

    _availableDataSources = _service.getAvailableDataSources();
    _updateAvailableFields();

    if (widget.report != null) {
      final config = widget.report!.configuration;
      _dataSource = config.dataSource;
      _selectedFields = List.from(config.fields);
      _filters = List.from(config.filters);
      _groupBy = config.groupBy;
      _aggregations = List.from(config.aggregations);
      _orderBy = config.orderBy;
      _limit = config.limit;
      _isShared = widget.report!.isShared;
      _updateAvailableFields();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _updateAvailableFields() {
    final dataSource = _availableDataSources.firstWhere(
      (ds) => ds.id == _dataSource,
    );
    setState(() {
      _availableFields = dataSource.availableFields;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedFields.isEmpty) {
      Helpers.showErrorSnackbar(context, 'Select at least one field');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final configuration = CustomReportConfiguration(
        dataSource: _dataSource,
        fields: _selectedFields,
        filters: _filters,
        groupBy: _groupBy,
        aggregations: _aggregations,
        orderBy: _orderBy,
        limit: _limit,
      );

      final data = {
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        'configuration': configuration.toJson(),
        'is_shared': _isShared,
      };

      if (widget.report == null) {
        await _service.createCustomReport(data);
      } else {
        await _service.updateCustomReport(widget.report!.id, data);
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Helpers.showErrorSnackbar(context, 'Failed to save report: $e');
      }
    }
  }

  void _addFilter() {
    if (_availableFields.isEmpty) return;

    setState(() {
      _filters.add(
        ReportFilter(
          field: _availableFields.first.name,
          operator: 'eq',
          value: '',
        ),
      );
    });
  }

  void _removeFilter(int index) {
    setState(() {
      _filters.removeAt(index);
    });
  }

  void _addAggregation() {
    final aggregatableFields = _availableFields
        .where((f) => f.isAggregatable)
        .toList();
    if (aggregatableFields.isEmpty) return;

    setState(() {
      _aggregations.add(
        ReportAggregation(
          field: aggregatableFields.first.name,
          function: 'sum',
          alias: 'total_${aggregatableFields.first.name}',
        ),
      );
    });
  }

  void _removeAggregation(int index) {
    setState(() {
      _aggregations.removeAt(index);
    });
  }

  Widget _buildFilterRow(int index, ReportFilter filter) {
    final field = _availableFields.firstWhere(
      (f) => f.name == filter.field,
      orElse: () => _availableFields.first,
    );

    return Card(
      color: Colors.grey[850],
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: filter.field,
                    decoration: const InputDecoration(
                      labelText: 'Field',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _availableFields.where((f) => f.isFilterable).map((
                      f,
                    ) {
                      return DropdownMenuItem(
                        value: f.name,
                        child: Text(f.displayName),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _filters[index] = ReportFilter(
                          field: value!,
                          operator: filter.operator,
                          value: filter.value,
                          value2: filter.value2,
                        );
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: filter.operator,
                    decoration: const InputDecoration(
                      labelText: 'Operator',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _getOperatorsForField(field).map((op) {
                      return DropdownMenuItem(
                        value: op['value'] as String,
                        child: Text(op['label'] as String),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _filters[index] = ReportFilter(
                          field: filter.field,
                          operator: value!,
                          value: filter.value,
                          value2: filter.value2,
                        );
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _removeFilter(index),
                  tooltip: 'Remove Filter',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: filter.value?.toString() ?? '',
                    decoration: InputDecoration(
                      labelText: filter.operator == 'between'
                          ? 'From Value'
                          : 'Value',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (value) {
                      _filters[index] = ReportFilter(
                        field: filter.field,
                        operator: filter.operator,
                        value: _convertValue(value, field.dataType),
                        value2: filter.value2,
                      );
                    },
                  ),
                ),
                if (filter.operator == 'between') ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: filter.value2?.toString() ?? '',
                      decoration: const InputDecoration(
                        labelText: 'To Value',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (value) {
                        _filters[index] = ReportFilter(
                          field: filter.field,
                          operator: filter.operator,
                          value: filter.value,
                          value2: _convertValue(value, field.dataType),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAggregationRow(int index, ReportAggregation agg) {
    return Card(
      color: Colors.grey[850],
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: agg.field,
                decoration: const InputDecoration(
                  labelText: 'Field',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: _availableFields.where((f) => f.isAggregatable).map((f) {
                  return DropdownMenuItem(
                    value: f.name,
                    child: Text(f.displayName),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _aggregations[index] = ReportAggregation(
                      field: value!,
                      function: agg.function,
                      alias: agg.alias,
                    );
                  });
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: agg.function,
                decoration: const InputDecoration(
                  labelText: 'Function',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'sum', child: Text('SUM')),
                  DropdownMenuItem(value: 'avg', child: Text('AVG')),
                  DropdownMenuItem(value: 'count', child: Text('COUNT')),
                  DropdownMenuItem(value: 'min', child: Text('MIN')),
                  DropdownMenuItem(value: 'max', child: Text('MAX')),
                ],
                onChanged: (value) {
                  setState(() {
                    _aggregations[index] = ReportAggregation(
                      field: agg.field,
                      function: value!,
                      alias: agg.alias,
                    );
                  });
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                initialValue: agg.alias,
                decoration: const InputDecoration(
                  labelText: 'Alias',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (value) {
                  _aggregations[index] = ReportAggregation(
                    field: agg.field,
                    function: agg.function,
                    alias: value,
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => _removeAggregation(index),
              tooltip: 'Remove Aggregation',
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, String>> _getOperatorsForField(ReportFieldDefinition field) {
    final commonOps = [
      {'value': 'eq', 'label': 'Equals'},
      {'value': 'neq', 'label': 'Not Equals'},
    ];

    if (field.dataType == 'string') {
      return [
        ...commonOps,
        {'value': 'like', 'label': 'Contains'},
        {'value': 'in', 'label': 'In List'},
      ];
    } else if (field.dataType == 'number' || field.dataType == 'date') {
      return [
        ...commonOps,
        {'value': 'gt', 'label': 'Greater Than'},
        {'value': 'gte', 'label': 'Greater or Equal'},
        {'value': 'lt', 'label': 'Less Than'},
        {'value': 'lte', 'label': 'Less or Equal'},
        {'value': 'between', 'label': 'Between'},
      ];
    } else if (field.dataType == 'boolean') {
      return commonOps;
    }

    return commonOps;
  }

  dynamic _convertValue(String value, String dataType) {
    if (value.isEmpty) return value;

    switch (dataType) {
      case 'number':
        return num.tryParse(value) ?? value;
      case 'boolean':
        return value.toLowerCase() == 'true';
      case 'date':
        return value; // Keep as string, will be parsed by backend
      default:
        return value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.report == null ? 'Create Custom Report' : 'Edit Custom Report',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _isLoading ? null : _save,
            tooltip: 'Save',
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Basic Info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Basic Information',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Report Name',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) => value?.trim().isEmpty ?? true
                          ? 'Name is required'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description (Optional)',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      title: const Text('Share with other users'),
                      value: _isShared,
                      onChanged: (value) => setState(() => _isShared = value),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Data Source
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Data Source',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _dataSource,
                      decoration: const InputDecoration(
                        labelText: 'Select Data Source',
                        border: OutlineInputBorder(),
                      ),
                      items: _availableDataSources.map((ds) {
                        return DropdownMenuItem(
                          value: ds.id,
                          child: Text(ds.name),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _dataSource = value!;
                          _selectedFields.clear();
                          _filters.clear();
                          _groupBy = null;
                          _aggregations.clear();
                          _orderBy = null;
                          _updateAvailableFields();
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Fields
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Select Fields',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              if (_selectedFields.length ==
                                  _availableFields.length) {
                                _selectedFields.clear();
                              } else {
                                _selectedFields = _availableFields
                                    .map(
                                      (f) => ReportField(
                                        name: f.name,
                                        displayName: f.displayName,
                                      ),
                                    )
                                    .toList();
                              }
                            });
                          },
                          icon: Icon(
                            _selectedFields.length == _availableFields.length
                                ? Icons.deselect
                                : Icons.select_all,
                          ),
                          label: Text(
                            _selectedFields.length == _availableFields.length
                                ? 'Deselect All'
                                : 'Select All',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_selectedFields.length} of ${_availableFields.length} fields selected',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._availableFields.map((field) {
                      final isSelected = _selectedFields.any(
                        (f) => f.name == field.name,
                      );
                      return CheckboxListTile(
                        title: Text(field.displayName),
                        subtitle: Text(
                          '${field.dataType} • ${field.isAggregatable ? "Aggregatable" : ""} ${field.isGroupable ? "Groupable" : ""}',
                        ),
                        value: isSelected,
                        dense: true,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _selectedFields.add(
                                ReportField(
                                  name: field.name,
                                  displayName: field.displayName,
                                ),
                              );
                            } else {
                              _selectedFields.removeWhere(
                                (f) => f.name == field.name,
                              );
                            }
                          });
                        },
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Filters
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Filters',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(
                            Icons.add_circle,
                            color: AppConstants.primaryColor,
                          ),
                          onPressed: _addFilter,
                          tooltip: 'Add Filter',
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_filters.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'No filters added',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      )
                    else
                      ..._filters.asMap().entries.map((entry) {
                        final index = entry.key;
                        final filter = entry.value;
                        return _buildFilterRow(index, filter);
                      }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Group By
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Group By (Optional)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _groupBy,
                      decoration: const InputDecoration(
                        labelText: 'Group By Field',
                        border: OutlineInputBorder(),
                        hintText: 'Select a field to group by',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('None'),
                        ),
                        ..._availableFields.where((f) => f.isGroupable).map((
                          field,
                        ) {
                          return DropdownMenuItem(
                            value: field.name,
                            child: Text(field.displayName),
                          );
                        }),
                      ],
                      onChanged: (value) {
                        setState(() => _groupBy = value);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Aggregations
            if (_groupBy != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Aggregations',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(
                              Icons.add_circle,
                              color: AppConstants.primaryColor,
                            ),
                            onPressed: _addAggregation,
                            tooltip: 'Add Aggregation',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_aggregations.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'No aggregations added',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        )
                      else
                        ..._aggregations.asMap().entries.map((entry) {
                          final index = entry.key;
                          final agg = entry.value;
                          return _buildAggregationRow(index, agg);
                        }),
                    ],
                  ),
                ),
              ),
            if (_groupBy != null) const SizedBox(height: 16),

            // Order By
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sort Order (Optional)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String>(
                            initialValue: _orderBy?.field,
                            decoration: const InputDecoration(
                              labelText: 'Sort By Field',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('None'),
                              ),
                              ..._selectedFields.map((field) {
                                return DropdownMenuItem(
                                  value: field.name,
                                  child: Text(field.displayName),
                                );
                              }),
                            ],
                            onChanged: (value) {
                              setState(() {
                                if (value == null) {
                                  _orderBy = null;
                                } else {
                                  _orderBy = ReportOrderBy(
                                    field: value,
                                    direction: _orderBy?.direction ?? 'asc',
                                  );
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _orderBy?.direction ?? 'asc',
                            decoration: const InputDecoration(
                              labelText: 'Direction',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'asc',
                                child: Text('Ascending'),
                              ),
                              DropdownMenuItem(
                                value: 'desc',
                                child: Text('Descending'),
                              ),
                            ],
                            onChanged: _orderBy != null
                                ? (value) {
                                    setState(() {
                                      _orderBy = ReportOrderBy(
                                        field: _orderBy!.field,
                                        direction: value!,
                                      );
                                    });
                                  }
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Limit
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Options',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      decoration: const InputDecoration(
                        labelText: 'Limit Results (Optional)',
                        border: OutlineInputBorder(),
                        hintText: 'e.g., 100',
                      ),
                      keyboardType: TextInputType.number,
                      initialValue: _limit?.toString(),
                      onChanged: (value) {
                        _limit = int.tryParse(value);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Save Button
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _save,
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: Text(
                widget.report == null ? 'Create Report' : 'Update Report',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
