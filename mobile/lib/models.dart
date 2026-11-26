import 'dart:math' as math;

class SensorReading {
  final int id, heel, ball, toe, stepCount;
  final String deviceId, sessionId;
  final DateTime deviceTs, createdAt;
  final double thighAx, thighAy, thighAz, thighGx, thighGy, thighGz;
  final double shankAx, shankAy, shankAz, shankGx, shankGy, shankGz, kneeAngle;
  SensorReading.fromJson(Map<String, dynamic> j)
      : id = (j['id'] as num).toInt(),
        deviceId = j['device_id'] as String,
        sessionId = j['session_id'] as String,
        deviceTs = DateTime.parse(j['device_ts'] as String).toUtc(),
        createdAt = DateTime.parse(j['created_at'] as String).toUtc(),
        heel = (j['heel'] as num).toInt(),
        ball = (j['ball'] as num).toInt(),
        toe = (j['toe'] as num).toInt(),
        thighAx = (j['thigh_ax'] as num).toDouble(),
        thighAy = (j['thigh_ay'] as num).toDouble(),
        thighAz = (j['thigh_az'] as num).toDouble(),
        thighGx = (j['thigh_gx'] as num).toDouble(),
        thighGy = (j['thigh_gy'] as num).toDouble(),
        thighGz = (j['thigh_gz'] as num).toDouble(),
        shankAx = (j['shank_ax'] as num).toDouble(),
        shankAy = (j['shank_ay'] as num).toDouble(),
        shankAz = (j['shank_az'] as num).toDouble(),
        shankGx = (j['shank_gx'] as num).toDouble(),
        shankGy = (j['shank_gy'] as num).toDouble(),
        shankGz = (j['shank_gz'] as num).toDouble(),
        kneeAngle = (j['knee_angle'] as num).toDouble(),
        stepCount = (j['step_count'] as num).toInt();
  double? get loadRatio => ball + toe == 0 ? null : heel / (ball + toe);
  double get thighGyro => math.sqrt(thighGx*thighGx+thighGy*thighGy+thighGz*thighGz);
  double get shankGyro => math.sqrt(shankGx*shankGx+shankGy*shankGy+shankGz*shankGz);
}

class WalkingSession {
  final String id, deviceId;
  final DateTime start, lastSample;
  final int steps, samples;
  final double maxAngle, variability;
  final double? ratio;
  WalkingSession.fromJson(Map<String, dynamic> j)
      : id=j['id'] as String, deviceId=j['device_id'] as String,
        start=DateTime.parse(j['started_at'] as String).toUtc(),
        lastSample=DateTime.parse(j['ended_at'] as String).toUtc(),
        steps=(j['step_count'] as num).toInt(), samples=(j['sample_count'] as num).toInt(),
        maxAngle=(j['max_knee_angle'] as num).toDouble(),
        variability=(j['angle_variability'] as num).toDouble(),
        ratio=(j['avg_heel_forefoot_ratio'] as num?)?.toDouble();
  Map<String,dynamic> toSummary() => {
    'session_id':id,'device_id':deviceId,'step_count':steps,
    'sample_count':samples,'max_knee_angle':maxAngle,
    'angle_variability':variability,'avg_heel_forefoot_ratio':ratio,
    'duration_seconds':lastSample.difference(start).inMilliseconds/1000,
  };
}

// Ordered by acquisition time, not receipt time: backfilled old data cannot make
// a disconnected device appear live. IDs deduplicate initial load + catch-up.
class ReadingWindow {
  final Map<int,SensorReading> _rows={};
  List<SensorReading> get rows {
    final result=_rows.values.toList()..sort((a,b) {
      final time=a.deviceTs.compareTo(b.deviceTs);
      return time==0 ? a.id.compareTo(b.id) : time;
    });
    return result;
  }
  SensorReading? get latest => _rows.isEmpty ? null : rows.last;
  void addAll(Iterable<SensorReading> values) {
    for(final r in values) { _rows[r.id]=r; }
    final sorted=rows;
    if(sorted.isEmpty) return;
    final cutoff=sorted.last.deviceTs.subtract(const Duration(seconds:30));
    _rows.removeWhere((id,r)=>r.deviceTs.isBefore(cutoff));
    final kept=rows;
    // Bound memory even if a faulty sender produces much more than 10 Hz.
    for(final r in kept.take(math.max(0,kept.length-1500))) { _rows.remove(r.id); }
  }
  void clear() => _rows.clear();
}

String connectionLabel({required bool connected, required DateTime now, SensorReading? latest}) {
  if(!connected) return 'Offline';
  if(latest==null || now.difference(latest.deviceTs).inMilliseconds>3000 || latest.deviceTs.isAfter(now.add(const Duration(seconds:3)))) {
    return 'Device silent';
  }
  return 'Live';
}

const screeningNote='Not a medical diagnosis. See a doctor or physiotherapist if pain persists.';
List<String> fallbackTips(WalkingSession s) => [
  'Check that both motion sensors are secure and aligned before comparing walks.',
  if(s.ratio!=null && s.ratio! > 2)
    'Heel loading was higher than forefoot loading. Check sensor placement and discuss persistent discomfort with a physiotherapist.',
  if(s.variability>15)
    'Knee motion varied during this session. Compare similar walking conditions; sensor movement can also cause variation.',
  'Choose a comfortable pace. Stop the session if movement causes pain.',
];
