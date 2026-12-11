import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'fake_call.dart';
import 'monitor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (firebaseEnabled) await Firebase.initializeApp(options: const FirebaseOptions(
    apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
    appId: String.fromEnvironment('FIREBASE_APP_ID'),
    messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
    projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
  ));
  runApp(const KavachApp());
}

class KavachApp extends StatelessWidget {
  const KavachApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kavach', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff194b63)),
      useMaterial3: true),
    home: firebaseEnabled ? StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (_, snapshot) => snapshot.data == null ? const SignIn() : const JourneyPage(),
    ) : const JourneyPage(),
  );
}

class SignIn extends StatefulWidget {
  const SignIn({super.key});
  @override
  State<SignIn> createState() => _SignInState();
}
class _SignInState extends State<SignIn> {
  final email = TextEditingController(), password = TextEditingController();
  String error = '';
  bool busy = false;
  Future<void> submit(bool register) async {
    setState(() { busy = true; error = ''; });
    try {
      if (register) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.text.trim(), password: password.text);
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.text.trim(), password: password.text);
      }
    } catch (_) { if (mounted) setState(() => error = 'Unable to authenticate; check your credentials.'); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Kavach • sign in')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Text('Safer journeys after dark', style: TextStyle(fontSize: 24)),
      TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
      TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
      const SizedBox(height: 16),
      FilledButton(onPressed: busy ? null : () => submit(false), child: const Text('Sign in')),
      OutlinedButton(onPressed: busy ? null : () => submit(true), child: const Text('Create account')),
      Text(error),
    ]),
  );
}

class JourneyPage extends StatefulWidget {
  const JourneyPage({super.key});
  @override
  State<JourneyPage> createState() => _JourneyPageState();
}

class _JourneyPageState extends State<JourneyPage> {
  final api = KavachApi(), monitor = JourneyMonitor(), shakes = ShakeDetector(), speech = SpeechToText();
  final source = TextEditingController(), destination = TextEditingController();
  final contact = TextEditingController(), question = TextEditingController();
  List<RouteWaypoint> route = [];
  Map<String, dynamic>? ranked;
  List<dynamic> reports = [];
  GeoPoint? current;
  String status = 'Plan a journey or score synthetic routes.';
  String? incident, delivery;
  String assistant = '';
  String category = 'poor_lighting';
  bool loading = false, active = false, fakeCall = false, escalating = false;
  bool voiceEnabled = false;
  DateTime? lastCheck, lastUpdate;
  int seconds = 0;
  Timer? checkTimer, scheduleTimer;
  StreamSubscription<Position>? gps;
  StreamSubscription<AccelerometerEvent>? motion;
  GoogleMapController? map;

  Future<void> run(Future<void> Function() fn) async {
    try { await fn(); } catch (e) {
      if (mounted) setState(() => status = e.toString());
    }
  }

  Future<void> plan(bool synthetic) async {
    setState(() => loading = true);
    try {
      final body = synthetic ? {'routes': [
        {'id':'slower-low-risk', 'duration_seconds':1200, 'path':[[12.9716,77.585],[12.952,77.59],[12.952,77.60],[12.9716,77.605]]},
        {'id':'fastest', 'duration_seconds':900, 'path':[[12.9716,77.585],[12.99,77.59],[12.99,77.60],[12.9716,77.605]]},
      ]} : {'source': source.text.trim(), 'destination': destination.text.trim(), 'mode':'walking'};
      final result = Map<String,dynamic>.from(await api.request('/safest-route', body: body));
      if (!mounted) return;
      setState(() {
        ranked = result;
        route = (result['safest']['waypoints'] as List).map((p) => RouteWaypoint.fromJson(p)).toList();
        status = 'Candidate routes ranked. Synthetic estimates, not verified safety.';
      });
      if (route.isNotEmpty) {
        map?.animateCamera(CameraUpdate.newLatLng(LatLng(route.first.point.lat, route.first.point.lng)));
      }
    } catch (e) { if (mounted) setState(() => status = e.toString()); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<GeoPoint> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Enable device location');
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw Exception('Location permission is required');
    }
    final p = await Geolocator.getCurrentPosition();
    return GeoPoint(p.latitude, p.longitude);
  }

  Future<void> start() async {
    if (route.isEmpty) throw Exception('Plan a route first');
    current = await locate();
    if (!mounted) return;
    setState(() { active = true; status = 'Foreground journey monitoring active.'; });
    lastCheck = DateTime.now();
    monitor.reset();
    scheduleTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (active && lastCheck != null && DateTime.now().difference(lastCheck!) >= const Duration(minutes: 10)) {
        beginCheck('Scheduled check-in');
      }
    });
    gps = Geolocator.getPositionStream(locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high, distanceFilter: 0,
    )).listen((p) async {
      if (!mounted || !active) return;
      current = GeoPoint(p.latitude,p.longitude);
      final now = DateTime.now();
      final reason = monitor.observe(current!, route, now);
      if (incident == null && reason != null && !escalating) beginCheck(reason);
      if (incident == null && lastCheck != null && now.difference(lastCheck!) >= const Duration(minutes: 10)) {
        beginCheck('Scheduled check-in');
      }
      if (incident != null && (lastUpdate == null || now.difference(lastUpdate!) >= const Duration(seconds: 15))) {
        lastUpdate = now;
        await run(() async {
          final update = await api.request('/sos/$incident', method:'PATCH', body:{'location':current!.toJson()});
          if (mounted && update['updateDelivery'] != null) setState(() => delivery = update['updateDelivery']);
        });
      }
      if (mounted) setState(() {});
    }, onError: (_) { if (mounted) setState(() => status = 'GPS stream unavailable; monitoring may be interrupted.'); });
    motion = accelerometerEventStream().listen((event) {
      if (shakes.update(event.x,event.y,event.z,DateTime.now())) openCall();
    });
  }

  void beginCheck(String reason) {
    if (!mounted || seconds > 0 || escalating || incident != null) return;
    setState(() { seconds = 30; status = reason; });
    checkTimer?.cancel();
    checkTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) { timer.cancel(); return; }
      setState(() => seconds--);
      if (seconds == 0) { timer.cancel(); run(() => triggerSos(reason)); }
    });
  }

  Future<void> triggerSos(String reason) async {
    if (escalating || incident != null) return;
    escalating = true;
    checkTimer?.cancel();
    if (mounted) setState(() => seconds = 0);
    try {
      final point = current ?? await locate();
      final event = await api.request('/sos', body: {
        'location':point.toJson(), 'contact':contact.text.trim(), 'reason':reason,
      });
      if (!mounted) return;
      setState(() {
        incident = event['id'];
        delivery = event['delivery'];
        status = 'SOS recorded. Delivery: $delivery. Use local emergency services if needed.';
      });
    } finally { escalating = false; }
  }

  void safe() {
    checkTimer?.cancel();
    monitor.reset();
    lastCheck = DateTime.now();
    setState(() { seconds = 0; status = 'Check-in acknowledged.'; });
  }

  Future<void> stop() async {
    checkTimer?.cancel(); scheduleTimer?.cancel(); await gps?.cancel(); await motion?.cancel(); await speech.stop();
    final id = incident;
    if (id != null) await api.request('/sos/$id', method:'PATCH', body:{'stop':true});
    if (!mounted) return;
    setState(() { incident = null; delivery = null; active = false; seconds = 0;
      voiceEnabled = false; status = 'Journey ended.'; });
  }

  Future<void> openCall() async {
    if (!mounted || fakeCall) return;
    fakeCall = true;
    try { await showFakeCall(context); } finally { fakeCall = false; }
  }

  Future<void> voice() async {
    if (voiceEnabled) { await speech.stop(); if (mounted) setState(() => voiceEnabled = false); return; }
    final ready = await speech.initialize(
      onStatus: (s) { if (mounted && (s == 'done' || s == 'notListening')) setState(() => voiceEnabled = false); },
      onError: (_) { if (mounted) setState(() { voiceEnabled = false; status = 'Voice recognition unavailable.'; }); },
    );
    if (!ready) throw Exception('Speech recognition unavailable');
    if (mounted) setState(() => voiceEnabled = true);
    await speech.listen(onResult: (result) {
      if (result.recognizedWords.toLowerCase().contains('kavach help')) {
        speech.stop(); if (mounted) setState(() => voiceEnabled = false);
        beginCheck('Wake word detected');
      }
    });
  }

  Future<void> submitReport() async {
    final point = current ?? await locate();
    await api.request('/reports', body: {'location':point.toJson(),'category':category});
    if (mounted) setState(() => status = 'Safety observation recorded for review.');
  }

  Future<void> loadReports() async {
    final response = await api.request('/reports', method: 'GET');
    if (mounted) setState(() => reports = List<dynamic>.from(response));
  }

  Future<void> sendSms() async {
    final phone = contact.text.trim(), point = current ?? await locate();
    if (phone.isEmpty) throw Exception('Enter a trusted contact');
    final uri = Uri(scheme:'sms', path:phone, query:'body=' + Uri.encodeComponent(
      'I may need help. My location: https://maps.google.com/?q=${point.lat},${point.lng}'));
    if (!await launchUrl(uri)) throw Exception('SMS composer unavailable');
  }

  Future<void> ask() async {
    final result = await api.request('/guidance', body:{'query':question.text.trim()});
    if (mounted) setState(() => assistant = '${result['answer']}\n\n${result['disclaimer']}');
  }

  String description(Map? r) {
    if (r == null) return '—';
    return '${((r['duration_seconds'] as num)/60).toStringAsFixed(1)} min • risk '
        '${((r['mean_risk'] as num)*100).toStringAsFixed(0)}% • coverage '
        '${((r['coverage'] as num)*100).toStringAsFixed(0)}%';
  }

  @override
  void dispose() {
    gps?.cancel(); motion?.cancel(); checkTimer?.cancel(); scheduleTimer?.cancel(); speech.stop(); map?.dispose();
    source.dispose(); destination.dispose(); contact.dispose(); question.dispose(); super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final polyline = route.map((p) => LatLng(p.point.lat,p.point.lng)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('KAVACH'), actions: [
        if (firebaseEnabled) IconButton(onPressed: () async { await run(stop); await FirebaseAuth.instance.signOut(); },
          icon: const Icon(Icons.logout), tooltip: 'Sign out')
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Safer journeys after dark', style: TextStyle(fontSize: 26,fontWeight:FontWeight.bold)),
        const Text('Academic prototype • synthetic risk estimates'),
        const SizedBox(height: 16),
        TextField(controller:source, decoration: const InputDecoration(labelText:'Start location')),
        TextField(controller:destination, decoration: const InputDecoration(labelText:'Destination')),
        const SizedBox(height: 8),
        FilledButton(onPressed: loading || active ? null : () => plan(false), child:const Text('Compare walking routes')),
        OutlinedButton(onPressed: loading || active ? null : () => plan(true), child:const Text('Score synthetic route examples')),
        if (ranked != null) ...[
          ListTile(title:const Text('Risk-aware choice'),subtitle:Text(description(ranked!['safest'])),leading:const Icon(Icons.shield_outlined)),
          ListTile(title:const Text('Fastest route'),subtitle:Text(description(ranked!['fastest'])),leading:const Icon(Icons.timer_outlined)),
        ],
        if (const bool.fromEnvironment('MAPS_ENABLED', defaultValue: false))
          SizedBox(height:260,child:GoogleMap(
            initialCameraPosition: const CameraPosition(target:LatLng(12.9716,77.5946),zoom:12),
            onMapCreated:(controller) => map=controller,
            polylines:{if (polyline.isNotEmpty) Polyline(polylineId:const PolylineId('risk-aware'),points:polyline,color:Colors.teal,width:5)},
            markers:{if (current != null) Marker(markerId:const MarkerId('current'),position:LatLng(current!.lat,current!.lng)),
              ...reports.map((r) => Marker(markerId:MarkerId(r['id']),
                position:LatLng((r['lat'] as num).toDouble(),(r['lng'] as num).toDouble()),
                infoWindow:InfoWindow(title:(r['category'] as String).replaceAll('_',' '))))}
          )),
        TextField(controller:contact,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Trusted contact number (optional)')),
        const Text('Only configure someone who consents to receive your location.'),
        Wrap(spacing:8,runSpacing:8,children:[
          FilledButton(onPressed: active ? null : () => run(start),child:const Text('Start monitoring')),
          OutlinedButton(onPressed: active || incident != null ? () => run(stop) : null,child:const Text('End journey / SOS')),
          OutlinedButton(onPressed: () => run(openCall),child:const Text('Fake call')),
          OutlinedButton(onPressed: () => run(voice),child:Text(voiceEnabled ? 'Stop voice' : 'Listen for “Kavach help”')),
          OutlinedButton(onPressed: () => beginCheck('Manual SOS'),child:const Text('SOS')),
          OutlinedButton(onPressed: () => run(sendSms),child:const Text('Share location via SMS')),
        ]),
        if (seconds > 0) Card(child:ListTile(
          title:Text('Are you safe? $seconds s remaining'),
          subtitle:Text(status),trailing:FilledButton(onPressed:safe,child:const Text("I'm safe")),
        )),
        Text(status,style:const TextStyle(fontWeight:FontWeight.w600)),
        if (incident != null) Text('Incident: $incident • Delivery: $delivery'),
        const Divider(),
        const Text('Community safety observation',style:TextStyle(fontSize:20)),
        DropdownButton<String>(value:category,onChanged:(v) => setState(() => category=v!),items:const [
          DropdownMenuItem(value:'poor_lighting',child:Text('Poor lighting')),
          DropdownMenuItem(value:'deserted',child:Text('Deserted stretch')),
          DropdownMenuItem(value:'safe_spot',child:Text('Potential safe spot')),
        ]),
        OutlinedButton(onPressed: () => run(submitReport),child:const Text('Submit geotagged report')),
        OutlinedButton(onPressed: () => run(loadReports),child:const Text('Refresh approved safety pins')),
        Text('${reports.length} approved safety observations'),
        const Divider(),
        const Text('Guidance assistant',style:TextStyle(fontSize:20)),
        TextField(controller:question,decoration:const InputDecoration(labelText:'Ask about safety, reporting or support')),
        OutlinedButton(onPressed: () => run(ask),child:const Text('Ask Kavach')),
        Text(assistant),
        const SizedBox(height:24),
        const Text('Use local emergency services if you are in immediate danger. Background monitoring and delivery require real-device validation.'),
      ]),
    );
  }
}
