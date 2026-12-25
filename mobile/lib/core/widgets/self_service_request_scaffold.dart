import 'package:material_ui/material_ui.dart';

import 'page_parts.dart';
import 'reveal.dart';

/// Kerangka halaman pengajuan karyawan: judul, penjelasan, lalu isi.
class SelfServiceRequestScaffold extends StatelessWidget {
  final String title;
  final String description;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final List<Widget> children;

  const SelfServiceRequestScaffold({
    super.key,
    required this.title,
    required this.description,
    this.appBar,
    this.bottomNavigationBar,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar ?? AppBar(title: Text(title)),
      bottomNavigationBar: bottomNavigationBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: revealAll([
                PageIntro(title: title, description: description),
                const SizedBox(height: 22),
                ...children,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
