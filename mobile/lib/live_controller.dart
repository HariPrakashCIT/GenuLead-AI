import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';

abstract interface class ReadingRepository {
  Future<List<SensorReading>> recent(String deviceId);
  Future<List<SensorReading>> after(String deviceId,int id);
  Future<void> watch(String deviceId,void Function(SensorReading) reading,void Function(bool) state);
  Future<void> close();
}

class SupabaseReadings implements ReadingRepository {
  final SupabaseClient client;
  RealtimeChannel? _channel;
  SupabaseReadings(this.client);
  @override
  Future<List<SensorReading>> recent(String deviceId) async {
    final rows=await client.from('sensor_readings').select().eq('device_id',deviceId)
      .order('created_at',ascending:false).order('id',ascending:false).limit(100);
    return rows.map(SensorReading.fromJson).toList();
  }
  @override
  Future<List<SensorReading>> after(String deviceId,int id) async {
    final rows=await client.from('sensor_readings').select().eq('device_id',deviceId)
      .gt('id',id).order('id').limit(1000);
    return rows.map(SensorReading.fromJson).toList();
  }
  @override
  Future<void> watch(String deviceId,void Function(SensorReading) reading,void Function(bool) state) async {
    await close();
    _channel=client.channel('readings-$deviceId').onPostgresChanges(
      event:PostgresChangeEvent.insert,schema:'public',table:'sensor_readings',
      filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'device_id',value:deviceId),
      callback:(payload) { try { reading(SensorReading.fromJson(payload.newRecord)); } catch(_) { state(false); } },
    )..subscribe((status,error)=>state(status==RealtimeSubscribeStatus.subscribed));
  }
  @override
  Future<void> close() async {
    final channel=_channel; _channel=null;
    if(channel!=null) { await client.removeChannel(channel); }
  }
}

class LiveController extends ChangeNotifier with WidgetsBindingObserver {
  final ReadingRepository repository;
  final String deviceId;
  final ReadingWindow window=ReadingWindow();
  late final Timer _frame;
  bool _disposed=false,_connected=false,_dirty=true,_catchingUp=false;
  int _cursor=0;
  String? error;
  String _lastLabel='Offline';
  DateTime? _lastSync;
  LiveController(this.repository,this.deviceId) {
    WidgetsBinding.instance.addObserver(this);
    _frame=Timer.periodic(const Duration(milliseconds:100),(_){
      if(_disposed) return;
      final current=status;
      if(_dirty || current!=_lastLabel) { _lastLabel=current; _dirty=false; notifyListeners(); }
      // Periodic overlap reconciliation covers a transaction that commits after
      // a higher identity ID. Realtime is still the low-latency primary path.
      if(_connected && (_lastSync==null || DateTime.now().difference(_lastSync!).inSeconds>=10)) {
        unawaited(catchUp());
      }
    });
  }
  String get status=>connectionLabel(connected:_connected,now:DateTime.now().toUtc(),latest:window.latest);
  void _merge(List<SensorReading> rows,{bool advance=false}) {
    if(_disposed) return;
    window.addAll(rows.where((r)=>r.deviceId==deviceId));
    if(advance) { for(final r in rows) { if(r.id>_cursor) _cursor=r.id; } }
    _dirty=true;
  }
  Future<void> start() async {
    try { _merge(await repository.recent(deviceId),advance:true); }
    catch(_) { error='Could not load readings. Check your connection and device access.'; }
    if(_disposed) return;
    await repository.watch(deviceId,(r)=>_merge([r]),(connected) {
      if(_disposed) return;
      _connected=connected; _dirty=true;
      if(connected) { unawaited(catchUp()); }
    });
  }
  Future<void> catchUp() async {
    if(_disposed || _catchingUp) return;
    _catchingUp=true;
    try {
      // Snapshot cursor only advances through REST pagination, never through an
      // insert callback, so reconnect callbacks cannot skip an unread backlog.
      while(!_disposed) {
        final rows=await repository.after(deviceId,_cursor);
        if(_disposed) break;
        _merge(rows,advance:true);
        if(rows.length<1000) break;
      }
      if(!_disposed) { _merge(await repository.recent(deviceId)); error=null; }
    } catch(_) { if(!_disposed) error='Reconnecting. Recent readings will reload when internet returns.'; }
    finally { _catchingUp=false; _lastSync=DateTime.now(); _dirty=true; }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if(state==AppLifecycleState.resumed) { unawaited(catchUp()); }
  }
  @override
  void dispose() {
    _disposed=true; _frame.cancel(); WidgetsBinding.instance.removeObserver(this);
    unawaited(repository.close()); window.clear(); super.dispose();
  }
}
