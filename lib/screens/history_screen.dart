import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'status_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Incident> _incidents = [];
  bool _loading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await AppScope.read(context).api.incidents(scope: 'all');
      if (!mounted) return;
      setState(() {
        _incidents = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _incidents.where((incident) {
      if (_filter == 'active') return incident.isActive;
      if (_filter == 'closed') return !incident.isActive;
      return true;
    }).toList();

    return Container(
      color: BoameColors.bg,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: SafeArea(
              bottom: false,
              child: const SizedBox(
                height: 58,
                child: Center(
                  child: Text(
                    'History',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: BoameColors.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: BoameColors.line),
          Expanded(
            child: pageWidth(
              context,
              RefreshIndicator(
                color: BoameColors.red,
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  children: [
                    const Text('Your emergency requests', style: BoameText.h1),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _FilterChip(
                          label: 'All',
                          selected: _filter == 'all',
                          onTap: () => setState(() => _filter = 'all'),
                        ),
                        const SizedBox(width: 8),
                        _FilterChip(
                          label: 'Active',
                          selected: _filter == 'active',
                          onTap: () => setState(() => _filter = 'active'),
                        ),
                        const SizedBox(width: 8),
                        _FilterChip(
                          label: 'Closed',
                          selected: _filter == 'closed',
                          onTap: () => setState(() => _filter = 'closed'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: BoameColors.red,
                          ),
                        ),
                      )
                    else if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 90),
                        child: Column(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: BoameColors.redSoft,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Icon(
                                Icons.inbox_outlined,
                                color: BoameColors.red,
                                size: 30,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No requests here yet',
                              style: BoameText.h2,
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'When you send an emergency request it will appear here.',
                              textAlign: TextAlign.center,
                              style: BoameText.bodyMuted,
                            ),
                          ],
                        ),
                      )
                    else
                      for (final incident in filtered) ...[
                        _IncidentCard(
                          incident: incident,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StatusScreen(
                                incidentId: incident.id,
                                initial: incident,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 11),
                      ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? BoameColors.red : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? BoameColors.red : BoameColors.lineStrong,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : BoameColors.inkSoft,
          ),
        ),
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({required this.incident, required this.onTap});
  final Incident incident;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: BoameColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CategoryAvatar(category: incident.category, size: 39),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              incident.ref,
                              style: BoameText.h3.copyWith(fontSize: 13),
                            ),
                            if (incident.isTest) ...[
                              const SizedBox(width: 6),
                              const Text(
                                'TEST',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: BoameColors.amberInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${categoryLabel(incident.category)} · ${timeAgo(incident.createdAt)}',
                          style: BoameText.small.copyWith(fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                  StatusChip(
                    status: incident.status,
                    falseAlarm: incident.falseAlarm,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                incident.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: BoameText.bodyMuted.copyWith(fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 13,
                    color: BoameColors.mutedLight,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      incident.locationNote.isNotEmpty
                          ? incident.locationNote
                          : 'GPS location shared',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BoameText.small.copyWith(fontSize: 10.5),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: BoameColors.mutedLight,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
