
import 'package:flutter/material.dart';

class MinimalistPrayerRow extends StatelessWidget {
  final String label;
  final bool sunnahBefore;
  final bool fard; 
  final bool sunnahAfter;
  final ValueChanged<bool> onSunnahBeforeChanged;
  final ValueChanged<bool> onFardChanged;
  final ValueChanged<bool> onSunnahAfterChanged;
  final bool showSunnahBefore;
  final bool showSunnahAfter;
  
  // New Localized Labels & Counts
  final String beforeLabel;
  final String fardLabel;
  final String afterLabel;
  final int? beforeCount;
  final int? afterCount;
  final int? fardCount; // User requested numbers

  const MinimalistPrayerRow({
    super.key,
    required this.label,
    required this.sunnahBefore,
    required this.fard,
    required this.sunnahAfter,
    required this.onSunnahBeforeChanged,
    required this.onFardChanged,
    required this.onSunnahAfterChanged,
    this.showSunnahBefore = true,
    this.showSunnahAfter = true,
    required this.beforeLabel,
    required this.fardLabel,
    required this.afterLabel,
    this.beforeCount,
    this.afterCount,
    this.fardCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        children: [
          // Prayer Name
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          // Checkboxes
          Expanded(
            flex: 7,
            child: Row(
               mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildCheckbox(sunnahBefore, onSunnahBeforeChanged, visible: showSunnahBefore, label: beforeLabel, count: beforeCount),
                const SizedBox(width: 4),
                _buildCheckbox(fard, onFardChanged, isMain: true, label: fardLabel, count: fardCount),
                const SizedBox(width: 4),
                _buildCheckbox(sunnahAfter, onSunnahAfterChanged, visible: showSunnahAfter, label: afterLabel, count: afterCount),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckbox(bool value, ValueChanged<bool> onChanged, {bool isMain = false, bool visible = true, required String label, int? count}) {
    if (!visible) return const SizedBox(width: 40); // Placeholder space

    return GestureDetector( // Use GestureDetector for better touch area
      onTap: () => onChanged(!value),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: isMain ? 40 : 34,
            height: isMain ? 40 : 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: value ? (isMain ? Colors.teal : Colors.teal.shade200) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: value ? (isMain ? Colors.teal : Colors.teal.shade200) : Colors.grey.shade300,
                width: 2,
              ),
            ),
            child: value
                ? Icon(Icons.check, size: isMain ? 24 : 18, color: Colors.white)
                : (count != null 
                    ? Text('$count', style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.bold)) 
                    : null),
          ),
          const SizedBox(height: 2),
          Text(
            label, 
            style: TextStyle(
              fontSize: 9, 
              color: Colors.grey.shade600,
              fontWeight: isMain ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
