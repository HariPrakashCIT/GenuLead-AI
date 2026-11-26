import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';
import 'live_controller.dart';
import 'charts.dart';
import 'history.dart';
import 'kneetrace_ui.dart';

ThemeData appTheme() => ThemeData(
  useMaterial3:true, scaffoldBackgroundColor:canvasColor,
  colorScheme:ColorScheme.fromSeed(seedColor:teal,brightness:Brightness.dark,surface:canvasColor),
  fontFamily:'Atkinson',
  textTheme:const TextTheme(
    headlineLarge:TextStyle(fontSize:34,fontWeight:FontWeight.w700,color:ink),
    headlineMedium:TextStyle(fontSize:28,fontWeight:FontWeight.w700,color:ink),
    titleLarge:TextStyle(fontSize:22,fontWeight:FontWeight.w700,color:ink),
    bodyLarge:TextStyle(fontSize:17,height:1.45,color:ink),
    bodyMedium:TextStyle(fontSize:15,height:1.4,color:ink),
  ),
  appBarTheme:const AppBarTheme(backgroundColor:canvasColor,foregroundColor:ink,centerTitle:false),
  inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:surfaceColor,
    border:OutlineInputBorder(borderRadius:BorderRadius.circular(12))),
  filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size(48,52))),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const preview=bool.fromEnvironment('KINETIX_PREVIEW');
  if(preview) {
    runApp(const MaterialApp(title:'KneeTrace design preview',debugShowCheckedModeBanner:false,
      home:KneeTraceApp()));
    return;
  }
  const url=String.fromEnvironment('SUPABASE_URL');
  const key=String.fromEnvironment('SUPABASE_ANON_KEY');
  String? setupError;
  try {
    if(!url.startsWith('https://') || key.isEmpty) throw const FormatException('Missing configuration');
    // Guard against accidentally shipping privileged JWTs.
    if(key.startsWith('sb_secret_')) throw const FormatException('Privileged key');
    if(key.split('.').length==3) {
      final payload=jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(key.split('.')[1])))) as Map;
      if(payload['role']!='anon') throw const FormatException('Only anon keys are permitted');
    }
    await Supabase.initialize(url:url,anonKey:key);
  } catch(_) { setupError='Start this build with the project URL and anon key. Server secrets must stay on the server.'; }
  runApp(KneeTrackerApp(setupError:setupError));
}

class KneeTrackerApp extends StatelessWidget {
  final String? setupError;
  const KneeTrackerApp({super.key,this.setupError});
  @override
  Widget build(BuildContext context)=>MaterialApp(title:'KneeTracker',debugShowCheckedModeBanner:false,theme:appTheme(),
    home:setupError!=null?Scaffold(body:SafeArea(child:Center(child:Padding(padding:const EdgeInsets.all(32),child:Text(setupError!))))):const AuthGate());
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState()=>_AuthGateState();
}
class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _auth;
  String? _userId;
  @override
  void initState() {
    super.initState(); _userId=Supabase.instance.client.auth.currentUser?.id;
    _auth=Supabase.instance.client.auth.onAuthStateChange.listen((event) {
      if(mounted) setState(()=>_userId=event.session?.user.id);
    });
  }
  @override
  void dispose() { _auth.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context)=>_userId==null?const LoginScreen():DeviceHome(key:ValueKey(_userId));
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final _form=GlobalKey<FormState>(),_email=TextEditingController(),_password=TextEditingController();
  bool _busy=false,_register=false; String? _message;
  @override
  void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }
  Future<void> _submit() async {
    if(!_form.currentState!.validate()) return;
    setState(() { _busy=true; _message=null; });
    try {
      if(_register) {
        await Supabase.instance.client.auth.signUp(email:_email.text.trim(),password:_password.text);
        if(mounted) setState(()=>_message='Check your email to confirm your account, then sign in.');
      } else {
        await Supabase.instance.client.auth.signInWithPassword(email:_email.text.trim(),password:_password.text);
      }
    } on AuthException catch(e) { if(mounted) setState(()=>_message=e.message); }
    catch(_) { if(mounted) setState(()=>_message='Could not connect. Check your internet and try again.'); }
    finally { if(mounted) setState(()=>_busy=false); }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(
    padding:const EdgeInsets.all(28),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),child:Form(key:_form,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Icon(Icons.directions_walk,size:52,color:teal),const SizedBox(height:24),
      Text('Know your\nwalking pattern.',style:Theme.of(context).textTheme.headlineLarge),
      const SizedBox(height:14),const Text('Pressure and knee motion, together. Sign in to see readings from your wearable.'),
      const SizedBox(height:36),
      TextFormField(controller:_email,keyboardType:TextInputType.emailAddress,autofillHints:const [AutofillHints.email],decoration:const InputDecoration(labelText:'Email'),
        validator:(v)=>v!=null && v.contains('@')?null:'Enter your email address'),
      const SizedBox(height:16),
      TextFormField(controller:_password,obscureText:true,autofillHints:const [AutofillHints.password],decoration:const InputDecoration(labelText:'Password'),
        validator:(v)=>v!=null && v.length>=8?null:'Use at least 8 characters',onFieldSubmitted:(_)=>_busy?null:_submit()),
      if(_message!=null) Padding(padding:const EdgeInsets.only(top:16),child:Text(_message!,semanticsLabel:_message)),
      const SizedBox(height:24),SizedBox(width:double.infinity,child:FilledButton(onPressed:_busy?null:_submit,child:Text(_busy?'Connecting…':_register?'Create account':'Sign in'))),
      TextButton(onPressed:_busy?null:()=>setState(() { _register=!_register; _message=null; }),child:Text(_register?'Already have an account? Sign in':'Create an account')),
      const SizedBox(height:28),const Text(screeningNote,style:TextStyle(color:muted,fontSize:13)),
    ])))))));
}

class DeviceHome extends StatefulWidget {
  const DeviceHome({super.key});
  @override
  State<DeviceHome> createState()=>_DeviceHomeState();
}
class _DeviceHomeState extends State<DeviceHome> {
  List<Map<String,dynamic>> _devices=[];
  String? _selected,_error; bool _loading=true;
  @override
  void initState() { super.initState(); unawaited(_load()); }
  Future<void> _load() async {
    try {
      final devices=await Supabase.instance.client.from('devices').select('id,name').order('name');
      if(mounted) setState(() { _devices=devices; _selected=devices.isEmpty?null:devices.first['id'] as String; _loading=false; _error=null; });
    } catch(_) { if(mounted) setState(() { _error='Could not load devices. Check your connection.'; _loading=false; }); }
  }
  Future<void> _signOut() async {
    try { await Supabase.instance.client.auth.signOut(scope:SignOutScope.local); }
    catch(_) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign-out failed. Please try again.'))); }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('KneeTracker'),actions:[IconButton(tooltip:'Refresh devices',onPressed:_load,icon:const Icon(Icons.refresh)),IconButton(tooltip:'Sign out',onPressed:_signOut,icon:const Icon(Icons.logout))]),
    body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Text(_error!)):_devices.isEmpty?
      const Center(child:Padding(padding:EdgeInsets.all(32),child:Text('No wearable is assigned to this account yet. Ask your project administrator to assign your device, then refresh.'))):
      Column(children:[Padding(padding:const EdgeInsets.fromLTRB(24,0,24,12),child:DropdownButtonFormField<String>(initialValue:_selected,
        decoration:const InputDecoration(labelText:'Wearable'),items:_devices.map((d)=>DropdownMenuItem(value:d['id'] as String,child:Text(d['name'] as String))).toList(),
        onChanged:(value)=>setState(()=>_selected=value))),
        if(_selected!=null) Expanded(child:ChangeNotifierProvider(
          key:ValueKey(_selected),create:(_)=>LiveController(SupabaseReadings(Supabase.instance.client),_selected!)..start(),
          child:LiveScreen(deviceId:_selected!),
        )),
      ]));
}

class LiveScreen extends StatelessWidget {
  final String deviceId;
  const LiveScreen({super.key,required this.deviceId});
  @override
  Widget build(BuildContext context) {
    final controller=context.watch<LiveController>(); final r=controller.window.latest;
    final label=controller.status;
    return ListView(padding:const EdgeInsets.fromLTRB(24,8,24,32),children:[
      Row(children:[Icon(label=='Live'?Icons.sensors:Icons.sensors_off,color:label=='Live'?teal:muted,size:20),
        const SizedBox(width:8),Text(label,style:TextStyle(color:label=='Live'?teal:muted,fontWeight:FontWeight.w700)),const Spacer(),
        TextButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>HistoryScreen(deviceId:deviceId))),icon:const Icon(Icons.history),label:const Text('History'))]),
      if(deviceId.startsWith('mock-')) const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('MOCK DEVICE · synthetic bench-test readings',style:TextStyle(color:orange,fontWeight:FontWeight.w700))),
      if(controller.error!=null) Padding(padding:const EdgeInsets.only(bottom:12),child:Text(controller.error!)),
      if(label!='Live') const Padding(padding:EdgeInsets.only(bottom:12),child:Text('Values below are the last received readings.',style:TextStyle(color:muted))),
      Section(title:'How your foot is loading',subtitle:'Raw pressure · 0–4095 ADC',child:PressureView(reading:r)),
      Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:surfaceColor,borderRadius:BorderRadius.circular(16)),child:
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:_stat(context,'Knee angle',r==null?'—':'${r.kneeAngle.toStringAsFixed(1)}°')),
          Expanded(child:_stat(context,'Steps',r?.stepCount.toString()??'—'))])),
      const SizedBox(height:16),Text('Heel / forefoot load ratio  ${r?.loadRatio?.toStringAsFixed(2)??'—'}',style:const TextStyle(color:muted)),
      const Text('Forefoot = ball + toe. Ratio is unavailable when forefoot is unloaded.',style:TextStyle(color:muted,fontSize:12)),
      const SizedBox(height:28),
      Section(title:'Knee motion',subtitle:'Last 30 seconds · degrees',child:MetricChart(rows:controller.window.rows)),
      Section(title:'Rotation speed',subtitle:'Thigh in teal · shank in orange · °/s',child:MetricChart(rows:controller.window.rows,gyro:true)),
      if(r!=null) Text('Latest sample ${dateLabel(r.deviceTs)}',style:const TextStyle(color:muted,fontSize:12)),
      const SizedBox(height:20),const Text(screeningNote,style:TextStyle(color:muted,fontSize:13)),
    ]);
  }
  Widget _stat(BuildContext context,String label,String value)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,style:const TextStyle(color:Color(0xffc9e1ec))),const SizedBox(height:8),
    Text(value,style:const TextStyle(color:ink,fontSize:32,fontWeight:FontWeight.w700)),
  ]);
}
