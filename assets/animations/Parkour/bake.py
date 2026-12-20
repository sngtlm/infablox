"""Bake the ten connected wall actions. Use Blender in background with factory startup."""
import sys
sys.dont_write_bytecode = True
from pathlib import Path
from math import sin, cos, pi, atan2, degrees
D = Path(__file__).resolve().parent
sys.path[:0] = [str(D),str(D.parent)]
from traversal import R, V, SIDES, bake, sample, ease, elbow
import aim
import reach

# Timed to the controller's .20s load and .22s mantle.
CORE = {'LedgeHangIdle':(60,True), 'LedgeJumpCoil':(6,False), 'LedgeJumpUp':(11,False),
        'LedgeShimmyLeft':(18,True),'LedgeShimmyRight':(18,True),'LedgeMantle':(7,False)}
REACH = {'LedgeReachLeft':(36,True), 'LedgeReachRight':(36,True)}
AIM = {'LedgeAimLeft':(36,True), 'LedgeAimRight':(36,True)}

# Height, wall approach, chest pitch, yaw, roll, gaze, thigh, knee, leg stagger.
HANG = (-.126,.018,-7,0,0,17,70,90,12)
TUCK = (-.147,.063,-17,3,-3,24,111,133,9)
COIL = {0:HANG, 2:(-.132,.028,-10,1,-1,19,82,103,15), 5:TUCK, 6:TUCK}
JUMP = {0:TUCK, 2:(-.069,.043,-10,5,-5,23,65,93,22),
        4:(.013,-.005,2,6,-5,19,16,38,21), 6:(.007,.001,5,4,-3,16,9,29,15),
        8:(-.046,.014,1,2,-2,16,34,61,20),
        10:(-.15,.018,-10,0,0,17,76,99,13),11:HANG}
MANTLE = {0:TUCK, 1:(-.118,.078,-23,-3,2,20,98,120,15),
          3:(-.035,.112,-47,-12,9,20,67,84,46),
          5:(-.085,.048,-39,-8,5,16,64,91,35),
          6:(-.116,.009,-27,-4,3,10,61,87,20),
          7:(-.074,0,-17,0,0,7,42,64,9)}


def grip(d,studio,pelvis,chest,offset,move):
    # Keep wrist targets fixed in root space. The much wider R15 shoulder needs
    # its own solution, including its non-vertical shoulder-to-elbow vector.
    waist,sx,sy,ex,ey,w = ((.14019,.34006,.50628,.17519,.27088,.28241)
                            if studio else (.15,.226,.35,0,.31,.28))
    target = V((d*.408,.812,-.429) if studio else (d*.291,.703,-.386))+move
    shoulder = offset + pelvis@V((0,waist,0)) + chest@V((d*sx,sy,0))
    delta = target-shoulder
    arm = V((d*ex,-ey,0))
    fore = V((0,-w,0))
    mid = elbow(delta,V((d*.76,-1,.46)),arm.length,w)
    a = R(77,-d*8,d*6)
    b = R(146,-d*8,d*4)
    return ((a@arm).rotation_difference(mid).to_matrix()@a,
            (b@fore).rotation_difference(delta-mid).to_matrix()@b,
            R(97,0,d*4))


def launch(i,d,inset):
    # Throw the right shoulder a little earlier, then let the other arm catch up.
    upper,flex,hand,spread = sample({
        0:(77,64,98,19),2:(63+d*5,49,93,21),4:(109+d*13,35,119,21),
        6:(148+d*5,15,126,14),8:(143+d*3,20,112,13),11:(81,59,97,17)},i)
    a = R(upper,-d*9,d*spread)@R(0,0,-d*inset)
    return a,R(upper+flex,-d*8,d*5),R(hand,0,d*5)


def press(i,d,inset):
    upper,flex,hand = sample({0:(78,64,97),2:(46,74,92),3:(20,59,74),
                               4:(6,27,71),5:(7,19,53),7:(9,30,30)},i)
    a = R(upper+d*5,-d*6,d*16)@R(0,0,-d*inset)
    return a,R(upper+flex+d*4,-d*7,d*5),R(hand,0,d*5)


def motion(name,i,n,studio):
    u,t = i/n,2*pi*i/n
    face = int(name.endswith('Right'))-int(name.endswith('Left'))
    single = aim if name in AIM else reach if name in REACH else None
    shimmy = face if 'Shimmy' in name else 0
    wind = name=='LedgeJumpCoil'
    flight = name=='LedgeJumpUp'
    vault = name=='LedgeMantle'
    breath = sin(t) if 'Idle' in name else 0
    keys = COIL if wind else JUMP if flight else MANTLE if vault else {0:HANG,n:HANG}
    rise,near,pitch,yaw,roll,gaze,hip,knee,stagger = sample(keys,i)
    drift = shimmy*sin(t)
    if single:
        pelvis,chest,offset = single.stance(face)
        head = single.look(face,t,chest)
    else:
        pitch += 1.25*breath
        pelvis = R(pitch*.31,-yaw*.5+9*drift,roll*.36-5*drift)
        chest = R(pitch,yaw+2*breath-11*drift,roll+7*drift)
        offset = V((.012*breath-.042*drift,rise+.01*breath-.025*drift**2,-near))
        head = chest.transposed()@R(gaze+2*breath,-10*breath**3-34*shimmy*ease(u*2)*ease(2-u*2),roll*.4)
    rot = {'HumanoidRootPart':R(),'LowerTorso':pelvis,'UpperTorso':pelvis.transposed()@chest,'Head':head}
    inset = degrees(atan2(.500534,.773932)) if studio else 0
    for label,d in SIDES:
        lead = d*shimmy>0
        step = 2*u-(0 if lead else 1)
        lift = sin(pi*max(0,min(1,step)))**2 if shimmy else 0
        foot = sin(pi*max(0,min(1,(step-.16)/.84)))**2 if shimmy else 0
        travel = shimmy*(ease(step)-ease(u))
        if single and d==face:
            arms = single.arm(d,t,inset)
        else:
            # Account for the movement controller lowering the root by .42 studs.
            drop = .147*sin(pi*.5*u) if wind else .147 if flight or vault else 0
            move = V((.31*travel,.042*lift+drop,.067*lift))
            if i==0 or not (flight or vault):
                arms = grip(d,studio,pelvis,chest,offset,move)
            else:
                arms = launch(i,d,inset) if flight else press(i,d,inset)
                # Follow the rising shoulder during release, then find the next grip.
                if i<3 or (flight and i>=9):
                    move.y = .147*(1-i/3) if i<3 else 0
                    support = grip(d,studio,pelvis,chest,offset,move)
                    blend = ease(i/3) if i<3 else 1-ease((i-8)/3)
                    arms = [a.to_quaternion().slerp(b.to_quaternion(),blend).to_matrix()
                            for a,b in zip(support,arms)]
        a,b,c = arms
        rot[label+'UpperArm'] = chest.transposed()@a
        rot[label+'LowerArm'] = a.transposed()@b
        rot[label+'Hand'] = b.transposed()@c
        # Let the leading knee collect, then swing the trailing foot under the hips.
        load = d*face if single else d
        thigh = hip+stagger*load+foot*23
        flex = knee+stagger*load*.68+foot*24
        ankle = 19
        if single:
            thigh += 8+2.1*sin(t-.4)
            flex += 6+2.8*sin(t-.7)
        if flight:
            ankle -= 32*sin(pi*u)**2
        if vault:
            ankle = 17+13*sin(pi*u)**2
        rot[label+'UpperLeg'] = pelvis.transposed()@R(thigh,-d*(11+3*foot),d*12+travel*33)
        rot[label+'LowerLeg'] = R(-flex)
        rot[label+'Foot'] = R(ankle+6*foot,0,-d*4)
    return rot,offset


bake(D,{**CORE,**REACH,**AIM},motion,'LedgeHangIdle',[
    ('poses.json','Install.luau',CORE),('reach.json','InstallReach.luau',REACH),
    ('aim.json','InstallAim.luau',AIM)])
