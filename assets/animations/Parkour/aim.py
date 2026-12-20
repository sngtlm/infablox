"""Open the torso toward the target, leaving the shooting arm free for tracking."""
from math import sin, cos
from traversal import R, V


def stance(d):
    return R(-6,-d*22,-d*4), R(-5,-d*51,-d*6), V((-d*.023,-.153,.035))


def look(d,t,chest):
    return chest.transposed()@R(4+.95*sin(t),-d*(105+1.35*sin(t-.6)),-d*(2+.6*cos(t)))


def arm(d,t,inset):
    # Lead with the palm. Keep the wrist open on the way back from each exhale.
    upper = R(0,-d*23,d*(86-inset+.78*sin(t)))
    lower = R(0,-d*(13+.7*sin(t-.42)),d*(98+1.05*sin(t-.42)))
    palm = lower@R(-4,-d*5,d*(52+1.6*sin(t-.85)))
    return upper,lower,palm
