import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const categories = [
    'Infrastructure',
    'Public order',
    'Sanitation',
    'Other',
  ];
  final _description = TextEditingController();
  String? _category;
  bool _submitting = false;
  bool _loading = true;
  List<Report> _reports = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final reports = await AppScope.read(context).api.reports();
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (_category == null) {
      setState(() => _error = 'Select a complaint category.');
      return;
    }
    if (_description.text.trim().length < 10) {
      setState(() => _error = 'Describe the issue in at least 10 characters.');
      return;
    }
    setState(() => _submitting = true);
    try {
      await AppScope.read(context).api.createReport(
        category: _category!,
        description: _description.text.trim(),
      );
      _description.clear();
      setState(() => _category = null);
      await _load();
      if (mounted) {
        showToast(
          context,
          'Report submitted. The control centre will review it.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BoameColors.bg,
      appBar: BoameTopBar(
        title: 'Non-Emergency Reports',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: pageWidth(
        context,
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: BoameColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('New complaint', style: BoameText.h2),
                  const SizedBox(height: 16),
                  const FormFieldLabel('Category'),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    hint: const Text('Select a category'),
                    decoration: const InputDecoration(),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: BoameColors.muted,
                    ),
                    items: [
                      for (final category in categories)
                        DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        ),
                    ],
                    onChanged: (value) => setState(() => _category = value),
                  ),
                  const SizedBox(height: 17),
                  const FormFieldLabel('Description'),
                  TextField(
                    controller: _description,
                    minLines: 4,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Describe the incident or concern in detail…',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: BoameColors.muted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'Your account location is attached so the community team can follow up.',
                          style: BoameText.small.copyWith(fontSize: 10.5),
                        ),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: BoameColors.redDeep,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  BoameButton(
                    label: 'Submit complaint',
                    loading: _submitting,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                Text(
                  'Previous complaints',
                  style: BoameText.h2.copyWith(fontSize: 17),
                ),
                const Spacer(),
                Text('${_reports.length} total', style: BoameText.small),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 30),
                child: Center(
                  child: CircularProgressIndicator(color: BoameColors.red),
                ),
              )
            else if (_reports.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 36),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: BoameColors.line),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 30,
                      color: BoameColors.mutedLight,
                    ),
                    SizedBox(height: 10),
                    Text('No complaints filed yet', style: BoameText.h3),
                    SizedBox(height: 4),
                    Text(
                      'Reports you submit will be listed here.',
                      style: BoameText.small,
                    ),
                  ],
                ),
              )
            else
              for (final report in _reports) ...[
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: BoameColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  report.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: BoameText.h3.copyWith(fontSize: 14),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${report.category} · ${fullDate(report.createdAt)}',
                                  style: BoameText.small.copyWith(
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusChip(status: report.status),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}
