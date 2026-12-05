import 'package:data_repository/data_repository.dart';
import 'package:flutter/material.dart';

import '../initialize.dart';
import 'requester_style.dart';

/// Username and password sign-in with DataRepository's auth, in the
/// requester's look. Connects the porter socket, then calls [onSignedIn].
class RequesterSignInView extends StatefulWidget {
  const RequesterSignInView({
    super.key,
    required this.onSignedIn,
    this.appId = 'com.iwayplus.navigation',
    this.title = 'Sign in',
    this.subtitle,
  });

  final VoidCallback onSignedIn;

  /// The `appId` sent with the sign-in.
  final String appId;
  final String title;

  /// Under the title; "To request porters on (server)." when null.
  final String? subtitle;

  @override
  State<RequesterSignInView> createState() => _RequesterSignInViewState();
}

class _RequesterSignInViewState extends State<RequesterSignInView> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _message;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _message = 'Enter your username and password.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await DataRepository.instance.auth.signIn(
        username: _username.text.trim(),
        password: _password.text,
        appId: widget.appId,
      );
      _password.clear();
      if (r.success) {
        await Initialize.porter.socket.connect();
        widget.onSignedIn();
        return;
      }
      _message = r.message ?? 'Sign-in failed';
    } catch (e) {
      _message = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final host = DataRepository.isReady ? Uri.parse(DataRepository.instance.config.baseUrl).host : null;
    return Scaffold(
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 64, 20, 24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(color: RequesterColors.amber, shape: BoxShape.circle),
                  child: const Icon(Icons.directions_walk, size: 30, color: RequesterColors.ink),
                ),
              ),
              const SizedBox(height: 24),
              Text(widget.title, style: headline),
              const SizedBox(height: 8),
              Text(
                widget.subtitle ?? (host == null ? 'To request porters.' : 'To request porters on $host.'),
                style: bodyMuted,
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _username,
                autofillHints: const [AutofillHints.username],
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: _hidden,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
                onSubmitted: (_) => _signIn(),
              ),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(_message!, style: const TextStyle(color: RequesterColors.red, fontSize: 15)),
                  ),
                ),
              const SizedBox(height: 28),
              PillButton(label: 'Sign in', busy: _busy, onPressed: _signIn),
            ],
          ),
        ),
      ),
    );
  }
}
