import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:pushengage_flutter_sdk/pushengage_flutter_sdk.dart';

import '../demo_theme.dart';
import '../sdk_event_log.dart';
import '../widgets/alert.dart';

/// Exercises the In-App Messaging surface: fires trigger events (with
/// optional JSON parameters) via `PushEngage.triggerIAMEvent` and
/// Custom-action button taps arrive on `PushEngage.onIAMCustomAction`
/// (subscribed on the home screen) and land in the event log. Also sets fixed
/// banner insets via `PushEngage.setInAppMessageInsets` .
/// Mirrors the RN InAppMessagingScreen.
class InAppMessagingScreen extends StatefulWidget {
  const InAppMessagingScreen({super.key});

  @override
  State<InAppMessagingScreen> createState() => _InAppMessagingScreenState();
}

class _InAppMessagingScreenState extends State<InAppMessagingScreen> {
  final TextEditingController _eventCtl = TextEditingController();
  final TextEditingController _paramsCtl = TextEditingController();
  final TextEditingController _insetTopCtl = TextEditingController(text: '0');
  final TextEditingController _insetBottomCtl =
      TextEditingController(text: '0');
  bool _triggering = false;

  @override
  void dispose() {
    _eventCtl.dispose();
    _paramsCtl.dispose();
    _insetTopCtl.dispose();
    _insetBottomCtl.dispose();
    super.dispose();
  }

  Future<void> _applyInsets() async {
    FocusScope.of(context).unfocus();
    final top = double.tryParse(_insetTopCtl.text.trim()) ?? -1;
    final bottom = double.tryParse(_insetBottomCtl.text.trim()) ?? -1;
    final res =
        await PushEngage.setInAppMessageInsets(top: top, bottom: bottom);
    if (!mounted) return;
    if (res.isSuccess) {
      final applied = res.data == true;
      final detail = applied
          ? 'top $top, bottom $bottom'
          : 'not supported on this platform or SDK version';
      SdkEventLog.instance.success('Set Banner Insets', detail);
      await showAlert(
          context,
          applied ? 'Insets applied' : 'Not applied',
          applied
              ? 'Top banners keep $top and bottom banners $bottom of extra space.'
              : 'The native SDK did not apply the insets.');
    } else {
      final msg = res.error.toString();
      SdkEventLog.instance.error('Set Banner Insets', msg);
      await showAlert(context, 'Set insets failed', msg);
    }
  }

  Future<void> _trigger() async {
    FocusScope.of(context).unfocus();
    final eventName = _eventCtl.text.trim();
    if (eventName.isEmpty) {
      await showAlert(context, 'Missing event name', 'Event name is required.');
      return;
    }

    Map<String, dynamic>? parameters;
    final paramsJson = _paramsCtl.text.trim();
    if (paramsJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(paramsJson);
        if (decoded is! Map<String, dynamic>) {
          await showAlert(context, 'Invalid parameters',
              'Parameters must be a JSON object.');
          return;
        }
        parameters = decoded;
      } on FormatException catch (e) {
        await showAlert(context, 'Invalid JSON', e.message);
        return;
      }
    }

    setState(() => _triggering = true);
    final res = await PushEngage.triggerIAMEvent(eventName, parameters);
    if (!mounted) return;
    setState(() => _triggering = false);
    if (res.isSuccess) {
      SdkEventLog.instance.success('Trigger In-App Event', eventName);
      await showAlert(context, 'Success',
          'Event triggered. A matching in-app message (if any is synced and eligible) will display.');
    } else {
      final msg = res.error.toString();
      SdkEventLog.instance.error('Trigger In-App Event', msg);
      if (mounted) await showAlert(context, 'Trigger failed', msg);
    }
  }

  Widget _button(String label, bool loading, VoidCallback onPressed) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: DemoColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 50),
      ),
      onPressed: _triggering ? null : onPressed,
      child: loading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white))
          : Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: DemoColors.header,
        foregroundColor: Colors.white,
        title: const Text('In-App Messaging',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Custom-action button taps arrive via '
              'PushEngage.onIAMCustomAction and are appended to the '
              'home-screen event log.',
              style: TextStyle(color: DemoColors.secondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _eventCtl,
              autocorrect: false,
              decoration: const InputDecoration(
                  labelText: 'Event name *',
                  hintText: 'e.g., onboarding_complete',
                  border: OutlineInputBorder(),
                  isDense: true),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _paramsCtl,
              autocorrect: false,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Parameters (JSON object)',
                  hintText: '{"step": "complete"}',
                  border: OutlineInputBorder(),
                  isDense: true),
            ),
            const SizedBox(height: 16),
            _button('Trigger In-App Event', _triggering, _trigger),
            const SizedBox(height: 32),
            const Text(
              'Banner insets: extra space (iOS points, Android dp) kept clear above top '
              'banners and below bottom banners, for example for a tab bar. '
              'Use 0 and 0 for the standard layout.',
              style: TextStyle(color: DemoColors.secondary),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _insetTopCtl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Top',
                      border: OutlineInputBorder(),
                      isDense: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _insetBottomCtl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Bottom',
                      border: OutlineInputBorder(),
                      isDense: true),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            _button('Set Banner Insets', false, _applyInsets),
          ],
        ),
      ),
    );
  }
}
