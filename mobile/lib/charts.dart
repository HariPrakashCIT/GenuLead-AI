import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'models.dart';

// KINETIX OA dark system: graphite base, mineral blue surface, electric mint
// for live measurements, and coral only for discomfort or unavailable data.
const ink=Color(0xfff3f7f6), teal=Color(0xff8ee8cf), orange=Color(0xffff9a78);
const canvasColor=Color(0xff101719), muted=Color(0xffb7c9c8);
const surfaceColor=Color(0xff1c292c), outlineColor=Color(0xff34484b);

class MetricChart extends StatelessWidget {
  final List<SensorReading> rows;
  final bool gyro;
  const MetricChart({super.key,required this.rows,this.gyro=false});
  @override
  Widget build(BuildContext context) {
    if(rows.length<2) {
      return const SizedBox(height:180,child:Center(child:Text('Waiting for motion readings')));
    }
    final start=rows.first.deviceTs;
    List<FlSpot> spots(double Function(SensorReading) value)=>rows.map((r)=>
      FlSpot(r.deviceTs.difference(start).inMilliseconds/1000,value(r))).toList();
    LineChartBarData line(double Function(SensorReading) value,Color color)=>LineChartBarData(
      spots:spots(value),isCurved:false,color:color,barWidth:2.5,
      dotData:const FlDotData(show:false),belowBarData:BarAreaData(show:false));
    return Semantics(label:gyro?'Thigh and shank gyroscope magnitude chart, degrees per second':'Knee angle chart, degrees',
      child:SizedBox(height:190,child:LineChart(LineChartData(
        lineBarsData:gyro?[line((r)=>r.thighGyro,teal),line((r)=>r.shankGyro,orange)]:[line((r)=>r.kneeAngle,orange)],
        borderData:FlBorderData(show:false),
        gridData:FlGridData(show:true,drawVerticalLine:false,getDrawingHorizontalLine:(_)=>
          const FlLine(color:outlineColor,strokeWidth:1)),
        titlesData:FlTitlesData(
          topTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),
          rightTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),
          bottomTitles:AxisTitles(sideTitles:SideTitles(showTitles:true,reservedSize:26,
            getTitlesWidget:(v,meta)=>Text('${v.toInt()}s',style:const TextStyle(fontSize:11,color:muted)))),
          leftTitles:AxisTitles(sideTitles:SideTitles(showTitles:true,reservedSize:42,
            getTitlesWidget:(v,meta)=>Text(v.toStringAsFixed(0),style:const TextStyle(fontSize:11,color:muted)))),
        ),
        lineTouchData:const LineTouchData(enabled:true),
      ),duration:Duration.zero)));
  }
}

class PressureView extends StatelessWidget {
  final SensorReading? reading;
  const PressureView({super.key,this.reading});
  @override
  Widget build(BuildContext context) {
    final labels=['Heel','Ball','Toe'];
    final values=[reading?.heel,reading?.ball,reading?.toe];
    return Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
      Semantics(label:reading==null?'Foot pressure map: no data':'Foot pressure map: heel ${values[0]}, ball ${values[1]}, toe ${values[2]} ADC',
        child:SizedBox(width:125,height:230,child:CustomPaint(painter:FootPainter(reading)))),
      const SizedBox(width:20),
      Expanded(child:Column(children:List.generate(3,(i)=>Padding(
        padding:const EdgeInsets.symmetric(vertical:12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(labels[i]),Text(values[i]?.toString()??'—',style:const TextStyle(fontWeight:FontWeight.w700))]),
          const SizedBox(height:9),
          LinearProgressIndicator(value:(values[i]??0)/4095,minHeight:10,borderRadius:BorderRadius.circular(5),color:teal,backgroundColor:const Color(0xffdcebed),
            semanticsLabel:'${labels[i]} raw pressure',semanticsValue:values[i]?.toString()??'No data'),
        ]))))),
    ]);
  }
}
class FootPainter extends CustomPainter {
  final SensorReading? reading;
  FootPainter(this.reading);
  @override
  void paint(Canvas canvas,Size size) {
    canvas.save(); canvas.scale(size.width/125,size.height/230);
    final shape=Path()..moveTo(68,10)..cubicTo(102,10,114,30,109,67)
      ..cubicTo(105,104,83,116,81,145)..cubicTo(79,173,99,211,70,220)
      ..cubicTo(27,234,23,196,30,161)..cubicTo(39,121,11,94,20,55)
      ..cubicTo(26,27,43,12,68,10)..close();
    canvas.drawPath(shape,Paint()..color=surfaceColor);
    canvas.drawPath(shape,Paint()..color=muted..style=PaintingStyle.stroke..strokeWidth=1.5);
    canvas.clipPath(shape);
    final points=[const Offset(58,187),const Offset(61,85),const Offset(72,35)];
    final values=[reading?.heel,reading?.ball,reading?.toe];
    for(var i=0;i<3;i++) {
      final pressure=(values[i]??0)/4095;
      canvas.drawCircle(points[i],18+pressure*13,Paint()..color=Color.lerp(outlineColor,teal,pressure)!);
      if(values[i]!=null) canvas.drawCircle(points[i],4,Paint()..color=Colors.white);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant FootPainter old)=>old.reading!=reading;
}

class Section extends StatelessWidget {
  final String title,subtitle;
  final Widget child;
  const Section({super.key,required this.title,required this.subtitle,required this.child});
  @override
  Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:24),child:Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(title,style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:4),Text(subtitle,style:const TextStyle(color:muted)),
      const SizedBox(height:14),child,
    ]));
}
