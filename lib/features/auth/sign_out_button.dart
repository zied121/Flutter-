import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme_controller.dart';
import 'auth_provider.dart';

class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key});

  @override
  Widget build(BuildContext context) {
    final name = context.watch<AuthProvider>().user?.name;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ThemeModeButton(),
        IconButton(
          tooltip: name == null ? 'Se déconnecter' : 'Se déconnecter ($name)',
          icon: const Icon(Icons.logout),
          onPressed: () => context.read<AuthProvider>().signOut(),
        ),
      ],
    );
  }
}
