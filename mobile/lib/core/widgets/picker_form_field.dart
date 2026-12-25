import 'package:material_ui/material_ui.dart';

import '../theme/app_radius.dart';

/// Kolom formulir yang isinya dipilih lewat dialog, misalnya tanggal atau jam.
class PickerFormField extends StatelessWidget {
  final String label;
  final String? value;
  final IconData icon;
  final String? Function() validator;
  final VoidCallback? onTap;

  const PickerFormField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.validator,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return FormField<void>(
      validator: (_) => validator(),
      builder: (field) => InkWell(
        onTap: onTap,
        borderRadius: AppRadius.field,
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            errorText: field.errorText,
            errorMaxLines: 3,
            suffixIcon: Icon(icon),
          ),
          child: value == null ? null : Text(value),
        ),
      ),
    );
  }
}
