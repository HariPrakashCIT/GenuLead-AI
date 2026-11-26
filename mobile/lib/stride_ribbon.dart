import 'dart:math' as math;
import 'package:flutter/material.dart';

const paper = Color(0xffefe4d0);
const blackInk = Color(0xff141412);
const charcoal = Color(0xff24231f);
const gold = Color(0xffc6a044);

/// Three independent sensor channels; no loop runs in real capture.
class StrideRibbon extends StatelessWidget {
  final List<double> values;
  final bool dark;
  final bool compact;
  final bool animate;
  final void Function(int)? onChannelTap;
  const StrideRibbon({super.key,required this.values,this.dark=false,this.compact=false,
    this.animate=true,this.onChannelTap});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context) || !animate;
    final strokes = <Widget>[];
    for (var i = 0; i < 3; i++) {
      strokes.add(AnimatedPositioned(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 310),
        curve: Curves.easeOutCubic,
        top: (compact ? 12.0 : 20.0) + i * (compact ? 30.0 : 66.0),
        left: 0, right: 0,
        child: GestureDetector(
          onTap: () => onChannelTap?.call(i),
          child: AnimatedContainer(
            duration: reduce ? Duration.zero : const Duration(milliseconds: 310),
            height: (compact ? 24.0 : 42.0) + values[i].clamp(0, 4095) / 4095 * (compact ? 4 : 10),
            child: CustomPaint(painter: _RibbonPainter(index:i,intensity:values[i]/4095,dark:dark)),
          ),
        ),
      ));
      if (!compact) {
        strokes.add(Positioned(right: 2, top: 25.0 + i * 66,
          child: IgnorePointer(child: Text(['HEEL','BALL','TOE'][i],
            style: TextStyle(fontSize: 11, letterSpacing: 1.3,
              fontWeight: FontWeight.w700,color: dark ? paper : blackInk))),
        ));
      }
    }
    return Semantics(
      label: 'Stride ribbon: heel ${values[0].round()}, ball ${values[1].round()}, toe ${values[2].round()} ADC counts',
      child: SizedBox(height:compact?118:265,child:Stack(children:strokes)),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  final int index; final double intensity; final bool dark;
  _RibbonPainter({required this.index,required this.intensity,required this.dark});
  @override
  void paint(Canvas canvas,Size size) {
    final w=size.width,h=size.height;
    final start=Offset(4,h*.74);
    final end=Offset(w*.71,h*.28);
    final curve=Path()..moveTo(start.dx,start.dy)
      ..cubicTo(w*.19,h*(-.20+index*.07+intensity*.2),w*.43,h*(1.22-index*.08-intensity*.22),end.dx,end.dy);
    final secondary=Path()..moveTo(2,h*.83)
      ..cubicTo(w*.23,h*.04,w*.46,h*.96,end.dx,end.dy+2);
    canvas.drawPath(secondary,Paint()..color=(dark?paper:blackInk).withValues(alpha:.16)
      ..style=PaintingStyle.stroke..strokeWidth=1);
    final width=(index==1?4.0:3.1)+intensity*10;
    canvas.drawPath(curve,Paint()..color=dark?paper:blackInk
      ..style=PaintingStyle.stroke..strokeWidth=width..strokeCap=StrokeCap.round);
    final joint=Offset(end.dx,end.dy);
    canvas.drawCircle(joint,3+math.min(5,intensity*8),Paint()..color=intensity>.08?gold:(dark?paper:blackInk));
    canvas.drawCircle(joint,8+intensity*6,Paint()..color=(dark?paper:blackInk).withValues(alpha:.48)
      ..style=PaintingStyle.stroke..strokeWidth=.7);
    if(intensity>.1) {
      canvas.drawArc(Rect.fromCircle(center:joint,radius:14+intensity*9),-.9,1.7,false,
        Paint()..color=gold.withValues(alpha:.72)..style=PaintingStyle.stroke..strokeWidth=1);
    }
  }
  @override
  bool shouldRepaint(covariant _RibbonPainter old)=>old.intensity!=intensity || old.dark!=dark || old.index!=index;
}
