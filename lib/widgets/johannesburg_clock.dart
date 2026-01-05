import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../utils/constants.dart';

class JohannesburgClock extends StatefulWidget {
  final bool showDate;
  final bool showSeconds;
  final double fontSize;
  final Color? textColor;
  final bool showBackground;
  final bool showTimezone;

  const JohannesburgClock({
    super.key,
    this.showDate = true,
    this.showSeconds = true,
    this.fontSize = 36, // Increased from 24 to 36
    this.textColor,
    this.showBackground = true,
    this.showTimezone = true,
  });

  @override
  State<JohannesburgClock> createState() => _JohannesburgClockState();
}

class _JohannesburgClockState extends State<JohannesburgClock> {
  late Timer _timer;
  late DateTime _currentTime;

  @override
  void initState() {
    super.initState();
    _currentTime = _getJohannesburgTime();
    _startTimer();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _startTimer() {
    // Update every second
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _currentTime = _getJohannesburgTime();
        });
      }
    });
  }

  DateTime _getJohannesburgTime() {
    // Johannesburg is in South Africa Standard Time (SAST) which is UTC+2
    final now = DateTime.now().toUtc().add(const Duration(hours: 2));
    return now;
  }

  String _formatTime() {
    final formatter = widget.showSeconds
        ? DateFormat('HH:mm:ss')
        : DateFormat('HH:mm');
    return formatter.format(_currentTime);
  }

  String _formatDate() {
    final formatter = DateFormat('EEEE, d MMMM y');
    return formatter.format(_currentTime);
  }

  @override
  Widget build(BuildContext context) {
    final defaultTextColor = widget.textColor ?? Colors.white;

    return widget.showBackground
        ? Container(
            padding: const EdgeInsets.all(16), // Increased padding
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 102), // 0.4 * 255 = 102
              borderRadius: BorderRadius.circular(16), // Increased radius
              border: Border.all(
                color: AppConstants.orangeColor.withValues(
                  alpha: 77,
                ), // Orange with 0.3 opacity
                width: 2.0, // Thicker border
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 77), // 0.3 * 255 = 77
                  blurRadius: 12,
                  spreadRadius: 2,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: _buildClockContent(defaultTextColor),
          )
        : _buildClockContent(defaultTextColor);
  }

  Widget _buildClockContent(Color textColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Time display with larger font
        Text(
          _formatTime(),
          style: TextStyle(
            fontSize: widget.fontSize,
            fontWeight: FontWeight.bold,
            color: textColor,
            fontFamily: 'Monospace',
            letterSpacing: 2.0, // Add letter spacing for better readability
            shadows: [
              Shadow(
                color: Colors.black.withValues(
                  alpha: 128,
                ), // Shadow for better visibility
                blurRadius: 2,
                offset: const Offset(1, 1),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        if (widget.showDate) ...[
          const SizedBox(height: 8), // Increased spacing
          // Date display
          Text(
            _formatDate(),
            style: TextStyle(
              fontSize: widget.fontSize * 0.45, // Slightly larger relative size
              color: Colors
                  .white, // Force fully white for day-of-week and date for contrast
              fontWeight: FontWeight.w500, // Slightly bolder
            ),
            textAlign: TextAlign.center,
          ),
          // Only show timezone if requested
          if (widget.showTimezone) ...[
            const SizedBox(height: 4),
            Text(
              'SAST (Johannesburg)',
              style: TextStyle(
                fontSize: widget.fontSize * 0.35,
                color: AppConstants.orangeColor, // Orange color for timezone
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ],
    );
  }
}
