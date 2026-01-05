import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/constants.dart';

class CustomTextField extends StatelessWidget {
  final String label;
  final String? hint;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLines;
  final int? maxLength;
  final Widget? suffixIcon;
  final bool readOnly;
  final VoidCallback? onTap;
  final void Function(String)? onChanged;
  final bool useLoginStyle;
  final IconData? prefixIcon;

  const CustomTextField({
    super.key,
    required this.label,
    this.hint,
    required this.controller,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.inputFormatters,
    this.maxLines = 1,
    this.maxLength,
    this.suffixIcon,
    this.readOnly = false,
    this.onTap,
    this.onChanged,
    this.useLoginStyle = true,
    this.prefixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: useLoginStyle
                ? Colors.white.withValues(alpha: 0.8)
                : AppConstants.textColor,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          validator: validator,
          inputFormatters: inputFormatters,
          maxLines: maxLines,
          maxLength: maxLength,
          readOnly: readOnly,
          onTap: onTap,
          onChanged: onChanged,
          style: TextStyle(
            color: useLoginStyle ? Colors.white : AppConstants.textColor,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: useLoginStyle
                  ? Colors.white.withValues(alpha: 0.5)
                  : Colors.grey,
            ),
            labelStyle: TextStyle(
              color: useLoginStyle
                  ? Colors.white.withValues(alpha: 0.8)
                  : Colors.grey,
            ),
            prefixIcon: prefixIcon != null
                ? Icon(
                    prefixIcon,
                    color: useLoginStyle ? Colors.white70 : Colors.grey,
                  )
                : null,
            suffixIcon: suffixIcon,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(useLoginStyle ? 12 : 8),
              borderSide: BorderSide(
                color: useLoginStyle
                    ? Colors.white.withValues(alpha: 0.3)
                    : Colors.grey.shade300,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(useLoginStyle ? 12 : 8),
              borderSide: BorderSide(
                color: useLoginStyle
                    ? Colors.white.withValues(alpha: 0.3)
                    : Colors.grey.shade300,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(useLoginStyle ? 12 : 8),
              borderSide: BorderSide(
                color: useLoginStyle ? Colors.white : AppConstants.accentColor,
                width: useLoginStyle ? 2 : 1,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(useLoginStyle ? 12 : 8),
              borderSide: BorderSide(color: AppConstants.errorColor),
            ),
            filled: true,
            fillColor: useLoginStyle
                ? Colors.transparent
                : (readOnly ? Colors.grey.shade100 : Colors.white),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }
}
