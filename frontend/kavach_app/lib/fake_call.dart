import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Simulated incoming-call workflow.
Future<void> showFakeCall(BuildContext context) async {
  await HapticFeedback.vibrate();
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true, builder: (context) => const _FakeCall(),
  ));
}

class _FakeCall extends StatefulWidget {
  const _FakeCall();
  @override
  State<_FakeCall> createState() => _FakeCallState();
}

class _FakeCallState extends State<_FakeCall> {
  bool accepted = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff10243a),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          const Text('Trusted contact', style: TextStyle(color: Colors.white, fontSize: 30)),
          const CircleAvatar(radius: 62, child: Icon(Icons.person, size: 64)),
          Text(accepted ? 'Call in progress' : 'Incoming call',
            style: const TextStyle(color: Colors.white70, fontSize: 22)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            if (!accepted) FloatingActionButton(
              heroTag: 'accept', backgroundColor: Colors.green,
              onPressed: () => setState(() => accepted = true), child: const Icon(Icons.call)),
            FloatingActionButton(heroTag: 'end', backgroundColor: Colors.red,
              onPressed: () => Navigator.pop(context), child: const Icon(Icons.call_end)),
          ]),
          const Text('Simulated call • no phone connection', style: TextStyle(color: Colors.white54)),
        ]),
      )),
    );
  }
}
