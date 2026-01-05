import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../utils/constants.dart';

class MonthlyCalendar extends StatefulWidget {
  final bool isInteractive;
  final void Function(DateTime)? onDateSelected;
  final DateTime? initialDate;
  final Color? textColor;
  final bool showBackground;
  final double? width; // Added width parameter for better control

  const MonthlyCalendar({
    super.key,
    this.isInteractive = true,
    this.onDateSelected,
    this.initialDate,
    this.textColor,
    this.showBackground = true,
    this.width,
  });

  @override
  State<MonthlyCalendar> createState() => _MonthlyCalendarState();
}

class _MonthlyCalendarState extends State<MonthlyCalendar> {
  late DateTime _currentMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _currentMonth = widget.initialDate ?? DateTime.now();
    _selectedDate = DateTime.now();
  }

  void _previousMonth() {
    if (!widget.isInteractive) return;

    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1);
    });
  }

  void _nextMonth() {
    if (!widget.isInteractive) return;

    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1);
    });
  }

  void _selectDate(DateTime date) {
    if (!widget.isInteractive) return;

    setState(() {
      _selectedDate = date;
    });

    if (widget.onDateSelected != null) {
      widget.onDateSelected!(date);
    }
  }

  List<Widget> _buildCalendarDays() {
    final days = <Widget>[];
    final daysInMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month + 1,
      0,
    ).day;

    // Get the weekday of the first day (0 = Monday, 6 = Sunday)
    final firstDayOfMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month,
      1,
    );
    int firstWeekday = firstDayOfMonth.weekday - 1; // 0-based (0 = Monday)

    // Add weekday headers
    final weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    for (var weekday in weekdays) {
      days.add(
        Container(
          alignment: Alignment.center,
          child: Text(
            weekday,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: widget.textColor ?? Colors.white,
            ),
          ),
        ),
      );
    }

    // Add empty cells for days before the first day of the month
    for (int i = 0; i < firstWeekday; i++) {
      days.add(Container());
    }

    // Add days of the month
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(_currentMonth.year, _currentMonth.month, day);
      final isToday = _isToday(date);
      final isSelected = _isSameDay(date, _selectedDate);

      days.add(
        GestureDetector(
          onTap: widget.isInteractive ? () => _selectDate(date) : null,
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? AppConstants.primaryColor
                  : isToday
                  ? AppConstants.primaryColor.withAlpha(77) // 0.3 * 255 = 77
                  : null,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                day.toString(),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isToday || isSelected
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: widget.textColor ?? Colors.white,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return days;
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  @override
  Widget build(BuildContext context) {
    final defaultTextColor = widget.textColor ?? Colors.white;

    // Calculate grid width for the calendar
    final gridWidth = widget.width ?? 300;

    final calendarContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Month and year header with navigation
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: Icon(
                Icons.chevron_left,
                color: widget.isInteractive
                    ? defaultTextColor
                    : defaultTextColor.withAlpha(128),
              ),
              onPressed: widget.isInteractive ? _previousMonth : null,
              padding: EdgeInsets.zero,
              iconSize: 20,
              splashRadius: 20,
            ),
            Text(
              DateFormat('MMMM - yyyy').format(_currentMonth),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: defaultTextColor,
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.chevron_right,
                color: widget.isInteractive
                    ? defaultTextColor
                    : defaultTextColor.withAlpha(128),
              ),
              onPressed: widget.isInteractive ? _nextMonth : null,
              padding: EdgeInsets.zero,
              iconSize: 20,
              splashRadius: 20,
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Calendar grid - let it size naturally
        SizedBox(
          width: gridWidth,
          child: GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            childAspectRatio: 1.2, // Square-ish cells to show all dates
            children: _buildCalendarDays(),
          ),
        ),
      ],
    );

    final content = widget.showBackground
        ? Container(
            width: widget.width, // Use provided width
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withAlpha(128),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withAlpha(51), // 0.2 * 255 = 51
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(51), // 0.2 * 255 = 51
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: calendarContent,
          )
        : SizedBox(
            width: widget.width, // Use provided width
            child: calendarContent,
          );

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: content,
    );
  }
}
