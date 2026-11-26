import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';
import 'charts.dart';

String dateLabel(DateTime date) {
  final d=date.toLocal();
  return '${d.day}/${d.month}/${d.year} · ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
}

class HistoryScreen extends StatefulWidget {
  final String deviceId;
  const HistoryScreen({super.key,required this.deviceId});
  @override
  State<HistoryScreen> createState()=>_HistoryScreenState();
}
class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<WalkingSession>> _sessions;
  @override
  void initState() { super.initState(); _sessions=_load(); }
  Future<List<WalkingSession>> _load() async {
    final rows=await Supabase.instance.client.from('sessions').select().eq('device_id',widget.deviceId)
      .order('started_at',ascending:false).limit(100);
    return rows.map(WalkingSession.fromJson).toList();
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Walking sessions')),
    body:RefreshIndicator(onRefresh:() async { setState(()=>_sessions=_load()); await _sessions; },
      child:FutureBuilder(future:_sessions,builder:(context,snapshot) {
        if(snapshot.hasError) return ListView(children:[const SizedBox(height:80),const Center(child:Text('Could not load sessions. Pull down to retry.'))]);
        if(!snapshot.hasData) return const Center(child:CircularProgressIndicator());
        final sessions=snapshot.data!;
        return ListView(padding:const EdgeInsets.all(24),children:[
          const Text('Compare walks under similar conditions.',style:TextStyle(color:muted)),const SizedBox(height:20),
          if(sessions.isEmpty) const Text('No sessions yet. Start your wearable to record a walk.'),
          ...sessions.map((s)=>ListTile(contentPadding:const EdgeInsets.symmetric(vertical:8),
            leading:const Icon(Icons.directions_walk,color:teal),
            title:Text(dateLabel(s.start)),subtitle:Text('${s.steps} steps · peak ${s.maxAngle.toStringAsFixed(1)}° · variation ${s.variability.toStringAsFixed(1)}°'),
            trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>SessionScreen(session:s))))),
          const SizedBox(height:24),const Text('Showing the latest 100 sessions. Raw charts are kept for seven days; summaries remain.',style:TextStyle(color:muted)),
        ]);
      })));
}

class SessionScreen extends StatefulWidget {
  final WalkingSession session;
  const SessionScreen({super.key,required this.session});
  @override
  State<SessionScreen> createState()=>_SessionScreenState();
}
class _SessionScreenState extends State<SessionScreen> {
  late Future<List<SensorReading>> _readings;
  late List<String> _tips;
  String _tipsSource='Offline guidance';
  bool _busy=false;
  @override
  void initState() { super.initState(); _tips=fallbackTips(widget.session); _readings=_load(); }
  Future<List<SensorReading>> _load() async {
    final client=Supabase.instance.client;
    final result=<SensorReading>[]; var offset=0;
    // Charts are bounded to the first 15 minutes; full-session summaries come
    // from the database, not this visualization subset.
    while(offset<9000) {
      final page=await client.from('sensor_readings').select().eq('device_id',widget.session.deviceId)
        .eq('session_id',widget.session.id).order('device_ts').order('id').range(offset,offset+999);
      result.addAll(page.map(SensorReading.fromJson));
      if(page.length<1000) break;
      offset+=1000;
    }
    return result;
  }
  Future<void> _recommend() async {
    setState(()=>_busy=true);
    try {
      final response=await Supabase.instance.client.functions.invoke('session-tips',body:{'summary':widget.session.toSummary()});
      final body=Map<String,dynamic>.from(response.data as Map);
      final tips=(body['tips'] as List).whereType<String>().take(5).toList();
      if(tips.isEmpty) throw const FormatException('Missing tips');
      if(mounted) setState(() { _tips=tips; _tipsSource=body['source']=='online'?'AI suggestions':'Rule-based guidance'; });
    } catch(_) {
      if(mounted) setState(() { _tips=fallbackTips(widget.session); _tipsSource='Offline guidance · online suggestions unavailable'; });
    } finally { if(mounted) setState(()=>_busy=false); }
  }
  @override
  Widget build(BuildContext context) {
    final s=widget.session;
    return Scaffold(appBar:AppBar(title:const Text('Session detail')),body:ListView(padding:const EdgeInsets.all(24),children:[
      Text(dateLabel(s.start),style:Theme.of(context).textTheme.headlineSmall),
      Text('Last sample ${dateLabel(s.lastSample)}',style:const TextStyle(color:muted)),const SizedBox(height:20),
      Wrap(spacing:24,runSpacing:12,children:[Text('${s.steps} steps'),Text('Peak ${s.maxAngle.toStringAsFixed(1)}°'),Text('Variation ${s.variability.toStringAsFixed(1)}°'),Text('Heel/forefoot ${s.ratio?.toStringAsFixed(2)??'—'}')]),
      const SizedBox(height:28),
      FutureBuilder(future:_readings,builder:(context,snapshot) {
        if(snapshot.hasError) return Column(children:[const Text('Charts could not load.'),TextButton(onPressed:()=>setState(()=>_readings=_load()),child:const Text('Retry charts'))]);
        if(!snapshot.hasData) return const Center(child:CircularProgressIndicator());
        final rows=snapshot.data!;
        if(rows.isEmpty) return const Text('Raw readings are no longer available. The session summary is retained.');
        return Column(children:[
          Section(title:'Knee motion',subtitle:'Degrees · first 15 minutes at most',child:MetricChart(rows:rows)),
          Section(title:'Rotation speed',subtitle:'Thigh in teal · shank in orange · °/s',child:MetricChart(rows:rows,gyro:true)),
        ]);
      }),
      Section(title:'For your next walk',subtitle:_tipsSource,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        ..._tips.map((tip)=>Padding(padding:const EdgeInsets.only(bottom:12),child:Text(tip))),
        OutlinedButton.icon(onPressed:_busy?null:_recommend,icon:const Icon(Icons.lightbulb_outline),label:Text(_busy?'Getting suggestions…':'Get online suggestions')),
      ])),
      const Text(screeningNote,style:TextStyle(color:muted)),
    ]));
  }
}
