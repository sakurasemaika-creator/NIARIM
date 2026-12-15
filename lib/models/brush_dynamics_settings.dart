/// Per-brush response to stylus tilt and drawing speed.
enum BrushDualBlendMode { multiply, screen, darken, lighten, addition, subtract, difference }

class BrushDynamicsSettings {
  final int tiltSizeStrength;
  final int tiltOpacityStrength;
  final int speedSizeStrength;
  final int speedOpacityStrength;
  final double speedReference;
  const BrushDynamicsSettings({this.tiltSizeStrength=0,this.tiltOpacityStrength=0,this.speedSizeStrength=0,this.speedOpacityStrength=0,this.speedReference=1800});
  static const defaults=BrushDynamicsSettings();
  static int _signed(Object? v)=>v is num&&v.isFinite?v.round().clamp(-100,100).toInt():0;
  static double _reference(Object? v)=>v is num&&v.isFinite?v.toDouble().clamp(100,5000).toDouble():1800;
  BrushDynamicsSettings copyWith({int? tiltSizeStrength,int? tiltOpacityStrength,int? speedSizeStrength,int? speedOpacityStrength,double? speedReference})=>BrushDynamicsSettings(
    tiltSizeStrength:(tiltSizeStrength??this.tiltSizeStrength).clamp(-100,100).toInt(),
    tiltOpacityStrength:(tiltOpacityStrength??this.tiltOpacityStrength).clamp(-100,100).toInt(),
    speedSizeStrength:(speedSizeStrength??this.speedSizeStrength).clamp(-100,100).toInt(),
    speedOpacityStrength:(speedOpacityStrength??this.speedOpacityStrength).clamp(-100,100).toInt(),
    speedReference:_reference(speedReference??this.speedReference),
  );
  Map<String,dynamic> toJson()=>{'tiltSizeStrength':tiltSizeStrength,'tiltOpacityStrength':tiltOpacityStrength,'speedSizeStrength':speedSizeStrength,'speedOpacityStrength':speedOpacityStrength,'speedReference':speedReference};
  factory BrushDynamicsSettings.fromJson(Object? raw){
    if(raw is! Map)return defaults;
    return BrushDynamicsSettings(tiltSizeStrength:_signed(raw['tiltSizeStrength']),tiltOpacityStrength:_signed(raw['tiltOpacityStrength']),speedSizeStrength:_signed(raw['speedSizeStrength']),speedOpacityStrength:_signed(raw['speedOpacityStrength']),speedReference:_reference(raw['speedReference']));
  }
  @override bool operator==(Object other)=>other is BrushDynamicsSettings&&tiltSizeStrength==other.tiltSizeStrength&&tiltOpacityStrength==other.tiltOpacityStrength&&speedSizeStrength==other.speedSizeStrength&&speedOpacityStrength==other.speedOpacityStrength&&speedReference==other.speedReference;
  @override int get hashCode=>Object.hash(tiltSizeStrength,tiltOpacityStrength,speedSizeStrength,speedOpacityStrength,speedReference);
}
