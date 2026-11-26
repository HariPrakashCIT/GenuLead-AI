import 'package:flutter/material.dart';
import 'charts.dart';

// Visual-only fixture. No Supabase initialization, device calls, or clinical data.
class PrototypeApp extends StatefulWidget {
  const PrototypeApp({super.key});
  @override
  State<PrototypeApp> createState()=>_PrototypeAppState();
}

class _PrototypeAppState extends State<PrototypeApp> {
  int page=0;
  bool walking=false;
  bool marked=false;
  int pain=0;
  final sections=['Home','Live walk','Symptoms','History','Insights'];
  @override
  Widget build(BuildContext context) {
    final theme=ThemeData(useMaterial3:true,brightness:Brightness.dark,scaffoldBackgroundColor:canvasColor,
      colorScheme:ColorScheme.fromSeed(seedColor:teal,brightness:Brightness.dark,surface:surfaceColor),
      appBarTheme:const AppBarTheme(backgroundColor:canvasColor),
      textTheme:const TextTheme(headlineMedium:TextStyle(fontSize:30,fontWeight:FontWeight.w700,color:ink),
        titleLarge:TextStyle(fontSize:21,fontWeight:FontWeight.w700,color:ink),
        bodyMedium:TextStyle(fontSize:15,color:ink)));
    return Theme(data:theme,child:Scaffold(
      appBar:AppBar(title:const Text('KINETIX OA',style:TextStyle(fontWeight:FontWeight.w800,letterSpacing:1)),
        actions:[IconButton(tooltip:'Wearable setup',icon:const Icon(Icons.settings_input_component),
          onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const _SetupPage()))),
          IconButton(tooltip:'Settings',icon:const Icon(Icons.settings_outlined),
            onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const _SettingsPage())))],
        bottom:PreferredSize(preferredSize:const Size.fromHeight(28),child:Container(width:double.infinity,color:orange,
          padding:const EdgeInsets.symmetric(vertical:5),child:const Center(child:Text('DESIGN PREVIEW · sample values · no device connected',
          style:TextStyle(color:canvasColor,fontSize:11,fontWeight:FontWeight.w800)))))),
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),
        child:ListView(padding:const EdgeInsets.all(22),children:[
          Text(sections[page],style:theme.textTheme.headlineMedium),const SizedBox(height:8),
          Text(_subtitle(),style:const TextStyle(color:muted)),const SizedBox(height:28),
          if(page==0) _home(),
          if(page==1) _live(),
          if(page==2) _symptoms(),
          if(page==3) _history(),
          if(page==4) _insights(),
        ])))),
      bottomNavigationBar:NavigationBar(selectedIndex:page,onDestinationSelected:(value)=>setState(()=>page=value),
        destinations:const [
          NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Home'),
          NavigationDestination(icon:Icon(Icons.directions_walk_outlined),selectedIcon:Icon(Icons.directions_walk),label:'Walk'),
          NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'Symptoms'),
          NavigationDestination(icon:Icon(Icons.history),label:'History'),
          NavigationDestination(icon:Icon(Icons.insights_outlined),selectedIcon:Icon(Icons.insights),label:'Insights'),
        ]),
    ));
  }
  String _subtitle()=>switch(page) {
    0=>'Your monitored leg, connection and latest check-in.',
    1=>'One leg. Three foot zones. Two motion sensors.',
    2=>'A short check-in can be saved without a walk.',
    3=>'Reopen a walk and compare similar sessions.',
    _=>'Review evidence before sharing it with a clinician.',
  };
  Widget _card(Widget child)=>Container(margin:const EdgeInsets.only(bottom:16),padding:const EdgeInsets.all(20),
    decoration:BoxDecoration(color:surfaceColor,borderRadius:BorderRadius.circular(22),border:Border.all(color:outlineColor)),child:child);
  Widget _home()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Row(children:[Icon(Icons.radio_button_unchecked,color:orange),SizedBox(width:9),Text('Prototype · no live device',style:TextStyle(color:orange,fontWeight:FontWeight.bold))]),
      const SizedBox(height:22),const Text('Right leg monitored',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold)),
      const SizedBox(height:7),const Text('Last real sample: unavailable',style:TextStyle(color:muted)),
      const SizedBox(height:18),const Divider(),const SizedBox(height:10),
      const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Wearable'),Text('Not connected',style:TextStyle(color:orange))]),
      const SizedBox(height:8),const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Cloud'),Text('Preview only',style:TextStyle(color:muted))]),
    ])),
    FilledButton.icon(onPressed:()=>setState(()=>page=1),icon:const Icon(Icons.directions_walk),label:const Text('Explore walk screen')),
    const SizedBox(height:24),
    _card(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Your next steps',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      SizedBox(height:12),Text('1. Fit the wearable\n2. Check each foot sensor\n3. Record a real walk\n4. Add a symptom check-in',style:TextStyle(height:1.8))])),
    _card(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Recent activity',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      SizedBox(height:12),Text('No real sessions yet. Sample cards are shown only on the History tab.',style:TextStyle(color:muted))])),
  ]);
  Widget _live()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(walking?'Preview walk in progress':'Ready to preview',style:const TextStyle(color:teal,fontWeight:FontWeight.w700)),
      const SizedBox(height:12),const Text('00:00',style:TextStyle(fontSize:52,fontWeight:FontWeight.w800)),
      const Text('No real session is being recorded',style:TextStyle(color:muted)),
    ])),
    FilledButton(onPressed:()=>setState(()=>walking=!walking),child:Text(walking?'End preview walk':'Start preview walk')),
    if(walking) OutlinedButton(onPressed:()=>setState(()=>marked=true),child:Text(marked?'Discomfort marked (preview)':'Mark discomfort')),
    const SizedBox(height:25),
    _card(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Foot sensor readings',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      SizedBox(height:8),Text('Sample ADC counts · 0–4095',style:TextStyle(color:muted)),SizedBox(height:20),
      _PressureBar('Heel',820),_PressureBar('Ball',620),_PressureBar('Toe',330)])),
    _card(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Knee motion',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      SizedBox(height:10),Text('Estimated angle unavailable until sensor alignment and validation.',style:TextStyle(color:muted)),
      SizedBox(height:18),Text('Thigh gyro     12.3 °/s',style:TextStyle(color:teal)),SizedBox(height:9),Text('Shank gyro   18.8 °/s',style:TextStyle(color:orange))])),
  ]);
  Widget _symptoms()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Where do you feel it?',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      const SizedBox(height:12),const Text('Diagram placeholder · select a location below',style:TextStyle(color:muted)),
      const SizedBox(height:15),Wrap(spacing:8,children:['Front','Back','Inside','Outside'].map((s)=>FilterChip(label:Text(s),selected:false,onSelected:(_){ })).toList()),
    ])),
    _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Pain right now',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      const Text('Preview control; no answer is saved',style:TextStyle(color:muted)),
      Slider(value:pain.toDouble(),max:10,divisions:10,label:'$pain',onChanged:(v)=>setState(()=>pain=v.round())),
      Text('$pain / 10',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    ])),
    OutlinedButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Preview only · no symptom entry saved'))),
      child:const Text('Preview check-in')),
  ]);
  Widget _history()=>Column(children:[
    _card(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Sample walk · design fixture',style:TextStyle(color:teal,fontSize:20,fontWeight:FontWeight.bold)),
      SizedBox(height:10),Text('Right leg · comfortable pace'),SizedBox(height:8),Text('126 monitored-foot strides · sample only',style:TextStyle(color:muted))])),
    _card(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Filters',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      SizedBox(height:10),Text('Leg     Date range     Activity',style:TextStyle(color:muted))])),
    const Text('History shown here is an example of placement and hierarchy. No record is loaded.',style:TextStyle(color:muted)),
  ]);
  Widget _insights()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _card(const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Clinician summary',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
      SizedBox(height:14),Text('The report will place measured findings beside symptom entries, quality notes and limits. The patient can preview it before sharing.'),
      SizedBox(height:16),Text('Evidence',style:TextStyle(color:teal,fontWeight:FontWeight.bold)),SizedBox(height:6),
      Text('No verified session selected.',style:TextStyle(color:muted)),
      SizedBox(height:16),Text('Discussion question',style:TextStyle(color:teal,fontWeight:FontWeight.bold)),SizedBox(height:6),
      Text('Which persistent symptoms should I discuss with my physiotherapist?')])),
    OutlinedButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Design preview only · PDF not generated'))),
      child:const Text('Preview report layout')),
    const SizedBox(height:18),const Text('Not a medical diagnosis. See a doctor or physiotherapist if pain persists.',style:TextStyle(color:muted)),
  ]);
}

class _PressureBar extends StatelessWidget {
  final String name; final int value;
  const _PressureBar(this.name,this.value);
  @override
  Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:14),child:Column(children:[
    Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(name),Text('$value ADC')]),
    const SizedBox(height:8),LinearProgressIndicator(value:value/4095,minHeight:9,color:teal,backgroundColor:outlineColor),
  ]));
}

class _SetupPage extends StatelessWidget {
  const _SetupPage();
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Wearable setup')),body:ListView(padding:const EdgeInsets.all(24),children:[
    const Text('Fit one leg at a time',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:14),
    const Text('Monitored leg and painful knee can be different.'),const SizedBox(height:24),
    for(final step in ['Choose monitored side','Place thigh and shank sensors','Place heel, ball and toe foot sensors','Press each sensor to check response','Record calibration separately'])
      ListTile(leading:const Icon(Icons.check_circle_outline,color:teal),title:Text(step)),
    const SizedBox(height:20),const Text('Preview only · no hardware check is running',style:TextStyle(color:orange)),
  ]));
}
class _SettingsPage extends StatelessWidget {
  const _SettingsPage();
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Settings & privacy')),body:ListView(padding:const EdgeInsets.all(24),children:const [
    ListTile(title:Text('Profile'),subtitle:Text('Monitored and painful sides')),
    ListTile(title:Text('External AI'),subtitle:Text('Off until consent is given')),
    ListTile(title:Text('Chart units'),subtitle:Text('ADC counts · g · degrees per second')),
    ListTile(title:Text('Local records'),subtitle:Text('Preview mode · no records stored')),
    ListTile(title:Text('Last sync'),subtitle:Text('Unavailable in preview')),
  ]));
}
