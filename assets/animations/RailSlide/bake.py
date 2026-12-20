"""Wire ride, drop-in, carve and launch. See ../traversal.py for bake instructions."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
from math import sin, cos, pi, atan2, degrees

D = Path(__file__).resolve().parent
sys.path.insert(0,str(D.parent))
from traversal import R, V, M, SIDES, bake, sample, elbow

# Sink, pelvis turn, fold, bank, arm spreads, elbow bends, foot lifts, sweep back.
RIDE = (.166,-33,37,4,40,29,19,24,0,0,32)
CATCH = (.314,-46,53,11,33,25,53,62,0,0,51)
ENTER = {0:(.092,-12,17,-6,76,63,16,24,.065,.21,9),
         2:(.164,-29,32,-2,57,49,28,37,0,.036,27),
         3:CATCH, 4:(.289,-44,54,12,31,23,48,57,0,0,54), 6:RIDE}
JUMP = {0:RIDE, 2:(.271,-42,48,8,28,20,38,51,0,0,52),
        4:(.105,-23,25,1,39,32,27,36,0,0,42),
        5:(.062,-16,16,-3,51,43,17,27,.024,.047,34),
        7:(.043,-7,12,-6,62,60,13,20,.063,.24,23),
        9:(.035,3,15,-5,74,70,10,19,.092,.32,10)}
SPEC = {'RailSlideEnter':(6,False),'RailSlideLoop':(36,True),
        'RailSlideLeanLeft':(24,True),'RailSlideLeanRight':(24,True),
        'RailSlideJump':(9,False)}


def leg_frame(up,forward):
    y = up.normalized()
    x = forward.cross(y).normalized()
    return M((x,y,x.cross(y))).transposed()


def motion(name,i,n,studio):
    key = ENTER if name.endswith('Enter') else JUMP if name.endswith('Jump') else {0:RIDE,n:RIDE}
    sink,yaw,fold,bank,ls,rs,le,re,lf,rf,sweep = sample(key,i)
    t = 2*pi*i/n
    side = int(name.endswith('Right'))-int(name.endswith('Left'))
    turn = side*(1-cos(t))*.5
    wave = sin(t) if n>=24 else 0
    ripple = sin(5*t) if n>=24 else 0
    # Hips lead, shoulders counterbalance and hands follow slightly later.
    hips = turn + side*.095*wave
    counter = turn - side*.105*wave
    shift = .099*hips + .015*wave
    sink += .045*abs(turn)+.012*wave+.003*ripple
    bank += 23*turn+3.5*wave
    pelvis = R(-fold*.25,yaw-6*hips,-bank*.35)
    chest = R(-fold+2.4*wave,yaw*.31-13*turn,-bank)
    rot = {'HumanoidRootPart':R(),'LowerTorso':pelvis,'UpperTorso':pelvis.transposed()@chest,
           'Head':chest.transposed()@R(-fold*.23,-14*hips,-bank*.27)}
    # R15 shoulders are inset, so compensate the diagonal shoulder-to-elbow link.
    inset = degrees(atan2(.500534,.773932)) if studio else 0
    hx,a,b,dy = (.17425,.32226,.35339,0) if studio else (.105,.42,.4,-.01)
    offset = V((shift,-sink,-.032))
    for label,d in SIDES:
        spread = (ls if d<0 else rs)-d*(20*counter+4*wave)+ripple*.75
        # Sweep behind the hips even when the elbows draw inward.
        upper = R(-sweep-4*d-4*wave,0,0)@R(0,0,d*(spread-inset))
        rot[label+'UpperArm'] = chest.transposed()@upper
        rot[label+'LowerArm'] = R((le if d<0 else re)+3*wave-4*d*counter,0,-d*4)
        rot[label+'Hand'] = R(-13+2*ripple,-d*8,d*(9+4*wave))
        start = pelvis@V((hx*d,dy,0))+offset
        target = V((0,-a-b+dy+(lf if d<0 else rf),d*.236))
        delta = target-start
        pole = V((d*.68+turn*.36,0,-1))
        mid = elbow(delta,pole,a,b)
        thigh = leg_frame(-mid,pole)
        shin = leg_frame(mid-delta,pole)
        rot[label+'UpperLeg'] = pelvis.transposed()@thigh
        rot[label+'LowerLeg'] = thigh.transposed()@shin
        rot[label+'Foot'] = shin.transposed()@R(-30*(lf if d<0 else rf),8 if d<0 else -30)
    return rot,offset


bake(D,SPEC,motion,'RailSlideLoop',[('poses.json','Install.luau',SPEC)])
