import 'package:flutter/material.dart';
import '../../core/config/environment_config.dart';

/// A separate debug-only entry gate before any account or network initialization.
class RemoteTestGate extends StatefulWidget {
  final Widget child;
  const RemoteTestGate({super.key, required this.child});

  @override
  State<RemoteTestGate> createState() => _RemoteTestGateState();
}

class _RemoteTestGateState extends State<RemoteTestGate> {
  final _controller = TextEditingController();
  bool _accepted = false;
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final valid = EnvironmentConfig.setRemoteTestAccess(
      _controller.text.trim(),
    );
    if (valid) _controller.clear();
    setState(() {
      _accepted = valid;
      _invalid = !valid;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!EnvironmentConfig.isRemoteTest || _accepted) return widget.child;
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('AquaVerse — isolated test')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enter the private tester access code provided by your test administrator. No real accounts or SMS are used.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Tester access code',
                    errorText: _invalid
                        ? 'Enter a valid tester access code'
                        : null,
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _submit, child: const Text('Continue')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
