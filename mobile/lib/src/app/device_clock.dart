import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DeviceClock extends StatefulWidget {
  const DeviceClock({this.compact = false, super.key});

  final bool compact;

  @override
  State<DeviceClock> createState() => _DeviceClockState();
}

class _DeviceClockState extends State<DeviceClock> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final datePattern = widget.compact
        ? 'dd/MM HH:mm:ss'
        : 'dd/MM/yyyy HH:mm:ss';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.compact ? 104 : 170),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              DateFormat(datePattern).format(_now),
              maxLines: 1,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}
