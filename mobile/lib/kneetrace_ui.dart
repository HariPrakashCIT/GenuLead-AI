import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'stride_ribbon.dart';

// Local visual journey. All data here is explicitly a fixture and never leaves
// the process. Replace this state with the authenticated repository for capture.
class KneeTraceApp extends StatefulWidget {
  const KneeTraceApp({super.key});
  @override
  State<KneeTraceApp> createState()=>_KneeTraceAppState();
}
class _KneeTraceAppState extends State<KneeTraceApp> with TickerProviderStateMixin {
  int page=0,painSide=0;
  bool walking=false,details=false,savedPain=false,aiConsent=false,largeText=false,reduced=false,hasSession=false;
  int? beforePain,afterPain,worstPain;
  String monitored='Right',activity='Walking',historyMetric='Pain',historyLeg='All legs',historyActivity='All activities';
  String? location,depth;
  final marks=<Duration>[];
  final values=<double>[0,0,0];
  final response=<bool>[false,false,false];
  DateTime? started,ended,lastSample;
  Timer? clock,demonstration;
  late final AnimationController arrival;
  @override
  void initState() {
    super.initState();
    arrival=AnimationController(vsync:this,duration:const Duration(milliseconds:420))..forward();
    clock=Timer.periodic(const Duration(milliseconds:200),(_){if(walking && mounted) setState((){});});
  }
  @override
  void dispose() { clock?.cancel(); demonstration?.cancel(); arrival.dispose(); super.dispose(); }
  void navigate(int next) {
    if(page==next) return;
    setState(()=>page=next);
    arrival.forward(from:0);
  }
  void demoPulse() {
    demonstration?.cancel();
    if (reducedNow) return;
    var tick=0;
    demonstration=Timer.periodic(const Duration(milliseconds:150),(timer) {
      if(!mounted || !walking) { timer.cancel(); return; }
      tick++;
      setState(() {
        for(var i=0;i<3;i++) { values[i]=math.max(0,950*math.sin((tick-i*4)*.29)); }
        lastSample=DateTime.now();
      });
    });
  }
  void startWalk() {
    if(walking) return;
    setState(() { walking=true; started=DateTime.now(); ended=null; marks.clear(); page=2; });
    arrival.forward(from:0); demoPulse();
  }
  void endWalk() {
    if(!walking) return;
    demonstration?.cancel();
    setState(() { walking=false; ended=DateTime.now(); hasSession=true; values.setAll(0,[0,0,0]); page=4; });
    arrival.forward(from:0);
  }
  void press(int i) {
    setState(() { values[i]=1800; response[i]=true; lastSample=DateTime.now(); });
    Future.delayed(const Duration(milliseconds:650),(){if(mounted && !walking) setState(()=>values[i]=0);});
  }
  Duration get elapsed=>started==null?Duration.zero:(ended??DateTime.now()).difference(started!);
  String get elapsedText {
    final d=elapsed;
    return '${d.inMinutes.remainder(60).toString().padLeft(2,'0')}:${d.inSeconds.remainder(60).toString().padLeft(2,'0')}';
  }
  bool get reducedNow=>reduced || MediaQuery.disableAnimationsOf(context);
  @override
  Widget build(BuildContext context) {
    final dark=page==2;
    final scale=largeText?1.15:1.0;
    final base=ThemeData(useMaterial3:true,brightness:dark?Brightness.dark:Brightness.light,
      scaffoldBackgroundColor:dark?charcoal:paper,
      colorScheme:ColorScheme.fromSeed(seedColor:gold,brightness:dark?Brightness.dark:Brightness.light,
        surface:dark?charcoal:paper),
      textTheme:TextTheme(bodyMedium:TextStyle(fontFamily:'Atkinson',fontSize:15*scale,color:dark?paper:blackInk),
        bodyLarge:TextStyle(fontFamily:'Atkinson',fontSize:17*scale,color:dark?paper:blackInk),
        titleMedium:TextStyle(fontFamily:'Atkinson',fontSize:16*scale,fontWeight:FontWeight.w700,color:dark?paper:blackInk)));
    final content= switch(page) {0=>home(),1=>setup(),2=>live(),3=>journal(),4=>results(),5=>history(),6=>insights(),_=>settings()};
    return Theme(data:base,child:Scaffold(
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),
        child:Column(children:[topbar(dark),Expanded(child:FadeTransition(opacity:reducedNow?const AlwaysStoppedAnimation(1):arrival,
          child:ListView(key:ValueKey(page),padding:const EdgeInsets.fromLTRB(27,12,27,30),children:content))),
          if(page!=2) navigation(),
        ])))),
    ));
  }
  Widget topbar(bool dark)=>Padding(padding:const EdgeInsets.fromLTRB(24,10,24,8),child:Row(children:[
    if(page!=0) IconButton(tooltip:'Back',onPressed:()=>navigate(page==2?0:page==4?5:0),icon:const Icon(Icons.arrow_back_ios_new,size:19)),
    if(page==0) const Text('KNEETRACE',style:TextStyle(fontFamily:'Atkinson',fontWeight:FontWeight.w800,letterSpacing:2.6,fontSize:13)),
    const Spacer(),
    Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(border:Border.all(color:dark?paper.withValues(alpha:.4):blackInk.withValues(alpha:.4)),borderRadius:BorderRadius.circular(14)),
      child:Text('DESIGN DEMO',style:TextStyle(fontFamily:'Atkinson',fontSize:10,letterSpacing:1,color:dark?paper:blackInk))),
    if(page==0) IconButton(tooltip:'Settings',onPressed:()=>navigate(7),icon:const Icon(Icons.tune,size:21)),
  ]));
  Widget navigation()=>Container(decoration:const BoxDecoration(border:Border(top:BorderSide(color:Color(0xffc3b8a4)))),
    child:Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
      navItem(Icons.home_outlined,'Home',0),navItem(Icons.directions_walk,'Walk',2),
      navItem(Icons.edit_outlined,'Journal',3),navItem(Icons.history,'History',5),navItem(Icons.article_outlined,'Report',6),
    ]));
  Widget navItem(IconData icon,String label,int target)=>InkWell(onTap:()=>navigate(target),child:SizedBox(width:68,height:58,
    child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icon,size:19,color:page==target?blackInk:blackInk.withValues(alpha:.55)),
      const SizedBox(height:2),Text(label,style:TextStyle(fontFamily:'Atkinson',fontSize:10,fontWeight:page==target?FontWeight.w700:FontWeight.w400))])));
  Text title(String value,{bool dark=false})=>Text(value,style:TextStyle(fontFamily:'serif',fontSize:49,
    height:1.0,color:dark?paper:blackInk));
  Widget small(String value,{bool dark=false})=>Text(value,style:TextStyle(fontFamily:'Atkinson',fontSize:13,
    height:1.45,color:dark?paper.withValues(alpha:.78):charcoal.withValues(alpha:.8)));
  Widget rule({bool dark=false})=>Divider(color:dark?paper.withValues(alpha:.32):blackInk.withValues(alpha:.3),height:29,thickness:.7);
  Widget action(String label,VoidCallback onTap,{bool pale=false,IconData? icon})=>SizedBox(width:double.infinity,height:54,
    child:FilledButton(onPressed:onTap,style:FilledButton.styleFrom(backgroundColor:pale?paper:blackInk,
      foregroundColor:pale?blackInk:paper,shape:const StadiumBorder()),
      child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[if(icon!=null)...[Icon(icon,size:18),const SizedBox(width:9)],
        Flexible(child:FittedBox(fit:BoxFit.scaleDown,child:Text(label,style:const TextStyle(fontFamily:'serif',fontSize:23))))])));
  Widget row(String left,String right,{VoidCallback? onTap})=>InkWell(onTap:onTap,child:Padding(padding:const EdgeInsets.symmetric(vertical:12),
    child:Row(children:[Expanded(child:Text(left,style:const TextStyle(fontFamily:'Atkinson',fontSize:15))),
      Text(right,style:const TextStyle(fontFamily:'Atkinson',fontSize:13)),if(onTap!=null) const Padding(padding:EdgeInsets.only(left:8),child:Icon(Icons.chevron_right,size:17))])));

  List<Widget> home()=>[
    const SizedBox(height:10),title('Walk with\nmore clarity.'),const SizedBox(height:9),small('A journal for one leg, one walk at a time.'),
    const SizedBox(height:20),StrideRibbon(values:values,compact:true,animate:!reducedNow),
    const SizedBox(height:13),row('MONITORED LEG',monitored,onTap:()=>navigate(1)),rule(),
    row('DEVICE','Not connected'),row('LAST REAL SAMPLE','Unavailable'),const SizedBox(height:22),
    action('Start demo walk',startWalk,icon:Icons.arrow_forward),const SizedBox(height:22),
    small('A demo walk is visual only. No readings are recorded or sent.'),const SizedBox(height:32),
    const Text('FROM THE JOURNAL',style:TextStyle(fontFamily:'Atkinson',fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.7)),
    rule(),row(hasSession?'Demo walk · just now':'No real session yet',hasSession?elapsedText:'Open history',onTap:()=>navigate(hasSession?4:5)),
    row('Wearable setup','Check sensors',onTap:()=>navigate(1)),
  ];
  List<Widget> setup()=>[
    title('Wearable setup'),const SizedBox(height:8),small('Choose the monitored leg. Press one sensor at a time.'),const SizedBox(height:24),
    SegmentedButton<String>(segments:const [ButtonSegment(value:'Left',label:Text('Left leg')),
      ButtonSegment(value:'Right',label:Text('Right leg'))],selected:{monitored},
      onSelectionChanged:(v)=>setState(()=>monitored=v.first)),const SizedBox(height:26),
    StrideRibbon(values:values,animate:!reducedNow,onChannelTap:press),rule(),
    ...List.generate(3,(i)=>Column(children:[row('${i+1}. ${['Heel','Ball','Toe'][i]} sensor',
      response[i]?'Responded · not calibrated':'Tap to test',onTap:()=>press(i)),rule()])),
    row('Thigh IMU','Unverified'),row('Shank IMU','Unverified'),
    const SizedBox(height:20),small('Bench-test taps move only the matching stroke. Physical sensor response needs the wearable.'),
    const SizedBox(height:25),action('Continue to walk',()=>navigate(0)),
  ];
  List<Widget> live()=>[
    const SizedBox(height:8),title('Live walk',dark:true),const SizedBox(height:7),small('DEMO SESSION · simulated signal',dark:true),
    const SizedBox(height:25),Center(child:Text(walking?elapsedText:'00:00',style:const TextStyle(fontFamily:'Atkinson',fontSize:70,
      color:paper,fontFeatures:[FontFeature.tabularFigures()]))),
    const SizedBox(height:10),StrideRibbon(values:values,dark:true,animate:!reducedNow),
    ...List.generate(3,(i)=>row('${['Heel','Ball','Toe'][i]} · ADC',values[i].round().toString())),
    const SizedBox(height:9),rule(dark:true),
    small(lastSample==null?'No sample yet':'Last demo sample ${TimeOfDay.fromDateTime(lastSample!).format(context)}',dark:true),
    const SizedBox(height:10),
    if(marks.isNotEmpty) Text('${marks.length} discomfort ${marks.length==1?'mark':'marks'} saved in demo',
      style:const TextStyle(color:gold,fontFamily:'Atkinson')),
    const SizedBox(height:12),LayoutBuilder(builder:(context,b)=>Row(children:[
      Expanded(child:OutlinedButton.icon(onPressed:walking?(){setState(()=>marks.add(elapsed));}:null,
        icon:const Icon(Icons.add,size:18),label:const Text('Mark discomfort'))),const SizedBox(width:12),
      Expanded(child:FilledButton(onPressed:walking?endWalk:startWalk,style:FilledButton.styleFrom(backgroundColor:paper,foregroundColor:blackInk),
        child:Text(walking?'End walk':'Restart demo'))),
    ])),
    const SizedBox(height:12),TextButton(onPressed:()=>setState(()=>details=!details),child:Text(details?'Hide traces':'Show raw traces and motion')),
    if(details)...[small('Raw ADC values are the three channel readings above. Motion traces require real hardware.',dark:true),
      small('Knee angle unavailable until synchronized, aligned two-IMU measurements are validated.',dark:true)],
  ];
  List<Widget> journal()=>[
    title('Where did it hurt?'),const SizedBox(height:8),small('A check-in can stand alone, without a walk.'),const SizedBox(height:23),
    Center(child:_KneeDiagram(selected:location,onSelect:(v)=>setState(()=>location=v))),const SizedBox(height:15),
    DropdownButtonFormField<String>(initialValue:location,decoration:const InputDecoration(labelText:'Pain location (optional)'),
      items:['Front','Back','Inside','Outside','Unsure'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
      onChanged:(v)=>setState(()=>location=v)),const SizedBox(height:12),
    SegmentedButton<int>(segments:const [ButtonSegment(value:0,label:Text('Left knee')),
      ButtonSegment(value:1,label:Text('Right knee'))],selected:{painSide},onSelectionChanged:(v)=>setState(()=>painSide=v.first)),
    const SizedBox(height:13),DropdownButtonFormField<String>(initialValue:depth,decoration:const InputDecoration(labelText:'Depth (optional)'),
      items:['Surface','Deep','Unsure'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
      onChanged:(v)=>setState(()=>depth=v)),rule(),
    painControl('Pain before walk',beforePain,(v)=>setState(()=>beforePain=v)),
    painControl('Pain after walk',afterPain,(v)=>setState(()=>afterPain=v)),
    TextButton(onPressed:()=>setState(()=>details=!details),child:Text(details?'Hide optional details':'Add optional details')),
    if(details)...[painControl('Worst pain during walk',worstPain,(v)=>setState(()=>worstPain=v)),
      const TextField(decoration:InputDecoration(labelText:'Stiffness, swelling, giving way, or notes'),maxLines:2)],
    const SizedBox(height:17),action('Save demo entry',(){setState(()=>savedPain=true);}),
    if(savedPain) const Padding(padding:EdgeInsets.only(top:12),child:Text('Demo entry · not synced',style:TextStyle(color:blackInk))),
  ];
  Widget painControl(String label,int? score,void Function(int?) change)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(label,style:const TextStyle(fontFamily:'Atkinson',fontWeight:FontWeight.w700))),
      Text(score==null?'Skipped':'$score / 10',style:const TextStyle(fontFamily:'Atkinson'))]),
    Slider(value:(score??0).toDouble(),max:10,divisions:10,label:score?.toString()??'Skipped',
      onChanged:(v)=>change(v.round())),
    TextButton(onPressed:()=>change(null),child:const Text('Skip this answer')),
  ]);
  List<Widget> results()=>[
    title('Walk results'),const SizedBox(height:8),small('DEMO SESSION · not measured on a wearable'),rule(),
    Row(crossAxisAlignment:CrossAxisAlignment.end,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(hasSession?elapsedText:'04:32',style:const TextStyle(fontFamily:'serif',fontSize:48)),small('Duration')])),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('—',style:TextStyle(fontSize:42)),small('Usable strides · unavailable')]))]),
    rule(),const Text('Peak sensor signal · ADC counts',style:TextStyle(fontFamily:'Atkinson',fontWeight:FontWeight.w700)),
    const SizedBox(height:18),metricBar('Heel',0),metricBar('Ball',0),metricBar('Toe',0),rule(),
    row('Contact time','Unavailable'),row('Data quality','Demo only'),row('Knee bend','Unvalidated'),
    const SizedBox(height:10),small('Dominant zone requires calibrated stance signals and usable strides. A brief peak alone cannot describe whole-foot loading.'),
    const SizedBox(height:24),action('Add pain check-in',()=>navigate(3)),const SizedBox(height:13),
    OutlinedButton(onPressed:()=>navigate(6),child:const Text('Review clinician summary')),
  ];
  Widget metricBar(String label,int value)=>Padding(padding:const EdgeInsets.only(bottom:14),child:Row(children:[SizedBox(width:50,child:Text(label)),
    Expanded(child:LinearProgressIndicator(value:value/4095,minHeight:7,color:gold,backgroundColor:blackInk.withValues(alpha:.12))),
    const SizedBox(width:12),Text('$value')])) ;
  List<Widget> history()=>[
    title('History & trends'),const SizedBox(height:9),small('One measure at a time. Missing records stay missing.'),const SizedBox(height:24),
    DropdownButtonFormField<String>(initialValue:historyMetric,decoration:const InputDecoration(labelText:'Measure'),
      items:['Pain','Contact time','Strides'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),
      onChanged:(v)=>setState(()=>historyMetric=v!)),const SizedBox(height:20),
    SizedBox(height:140,child:CustomPaint(painter:_HistoryPainter())),
    small('No verified trend yet. The illustration is an empty-state guide.'),rule(),
    Row(children:[Expanded(child:DropdownButton<String>(value:historyLeg,isExpanded:true,items:['All legs','Left','Right'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>historyLeg=v!))),
      const SizedBox(width:14),Expanded(child:DropdownButton<String>(value:historyActivity,isExpanded:true,items:['All activities','Walking','Stairs'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>historyActivity=v!)))]),
    rule(),row(hasSession?'Demo walk · just now':'No sessions in this preview',hasSession?elapsedText:'',onTap:hasSession?()=>navigate(4):null),
  ];
  List<Widget> insights()=>[
    title('Insights & report'),const SizedBox(height:8),small('A clinician can read the report without an app account.'),rule(),
    const Text('Observation',style:TextStyle(fontFamily:'Atkinson',fontWeight:FontWeight.w700)),const SizedBox(height:10),
    small('No verified walking measurements are available in this design preview.'),rule(),
    const Text('Patient-reported symptoms',style:TextStyle(fontFamily:'Atkinson',fontWeight:FontWeight.w700)),const SizedBox(height:10),
    small(savedPain?'A demo pain check-in was entered. It is not a clinical record.':'No symptom entry has been saved.'),rule(),
    const Text('What to discuss',style:TextStyle(fontFamily:'Atkinson',fontWeight:FontWeight.w700)),const SizedBox(height:10),
    small('Which symptoms should I discuss with my doctor or physiotherapist if they persist?'),rule(),
    small('Limitations: three FSRs measure local sensor signal, not whole-foot pressure or internal knee forces. Knee bend requires validated two-IMU alignment.'),
    const SizedBox(height:24),action('Preview sample report',()=>showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Report preview'),
      content:const Text('DESIGN DEMO\n\nNo verified session or clinician PDF exists yet. This preview shows placement only.\n\nNot a medical diagnosis.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))]))),
    const SizedBox(height:12),OutlinedButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sharing is unavailable for sample data'))),child:const Text('Share report')),
  ];
  List<Widget> settings()=>[
    title('Settings & privacy'),const SizedBox(height:12),small('Make this record useful on your terms.'),const SizedBox(height:20),
    row('Profile','Demo profile'),rule(),row('Monitored leg',monitored,onTap:()=>navigate(1)),rule(),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Larger text'),value:largeText,onChanged:(v)=>setState(()=>largeText=v)),rule(),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Reduce motion'),value:reduced,onChanged:(v)=>setState(()=>reduced=v)),rule(),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('External AI consent'),subtitle:const Text('Off in design preview'),value:aiConsent,onChanged:(v)=>setState(()=>aiConsent=v)),rule(),
    row('Sync status','Offline · preview'),row('Last successful sync','None'),row('Report sharing','Choose each time'),
    const SizedBox(height:12),small('All demo interactions stay in memory and disappear when the app closes.'),
  ];
}

class _KneeDiagram extends StatelessWidget {
  final String? selected;
  final ValueChanged<String> onSelect;
  const _KneeDiagram({required this.selected,required this.onSelect});
  @override
  Widget build(BuildContext context)=>Semantics(label:'Simple front and back knee location guide. Use the location selector below.',
    child:Column(children:[SizedBox(height:115,width:210,child:Row(children:[
      Expanded(child:GestureDetector(onTap:()=>onSelect('Front'),behavior:HitTestBehavior.opaque,
        child:CustomPaint(painter:_KneePainter(front:true,selected:selected=='Front')))),
      Expanded(child:GestureDetector(onTap:()=>onSelect('Back'),behavior:HitTestBehavior.opaque,
        child:CustomPaint(painter:_KneePainter(front:false,selected:selected=='Back')))),
    ])),const SizedBox(height:5),Text('Tap front or back · selected: ${selected??'none'}')]));
}
class _KneePainter extends CustomPainter {
  final bool front,selected;
  const _KneePainter({required this.front,required this.selected});
  @override
  void paint(Canvas canvas,Size s) {
    final pen=Paint()..color=blackInk..style=PaintingStyle.stroke..strokeWidth=1.3;
    {
      final x=s.width/2;
      canvas.drawLine(Offset(x-14,3),Offset(x-9,48),pen);canvas.drawLine(Offset(x+14,3),Offset(x+9,48),pen);
      canvas.drawOval(Rect.fromCenter(center:Offset(x,55),width:30,height:28),pen);
      canvas.drawLine(Offset(x-9,65),Offset(x-14,112),pen);canvas.drawLine(Offset(x+9,65),Offset(x+14,112),pen);
      canvas.drawCircle(Offset(x,55),selected?7:4,Paint()..color=selected?gold:paper);
    }
  }
  @override
  bool shouldRepaint(covariant _KneePainter old)=>selected!=old.selected || front!=old.front;
}
class _HistoryPainter extends CustomPainter {
  @override
  void paint(Canvas canvas,Size s) {
    final rule=Paint()..color=blackInk.withValues(alpha:.35)..strokeWidth=1;
    canvas.drawLine(Offset(0,s.height-15),Offset(s.width,s.height-15),rule);
    for(var i=0;i<5;i++) {
      final x=s.width*(i+1)/6;
      canvas.drawLine(Offset(x,s.height-20),Offset(x,s.height-10),rule);
    }
    final text=TextPainter(text:const TextSpan(text:'No measured sessions',style:TextStyle(color:blackInk,fontSize:13,fontFamily:'Atkinson')),
      textDirection:TextDirection.ltr)..layout();
    text.paint(canvas,Offset((s.width-text.width)/2,s.height/2));
  }
  @override
  bool shouldRepaint(covariant CustomPainter old)=>false;
}

