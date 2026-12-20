"""Lateral anticipation. The support shoulder and chest remain fixed."""
from math import sin, cos
from traversal import R, V


def stance(d):
    return R(-5,-d*6,-d*5), R(-9,-d*11,-d*10), V((d*.036,-.134,-.026))


def look(d,t,chest):
    return chest.transposed()@R(8+1.6*sin(t),-d*(67+3*sin(t-.45)),-d*(6+cos(t)))


def arm(d,t,inset):
    stretch = sin(t-.4)
    upper = R(0,d*9,d*(90-inset+1.35*sin(t)))
    lower = R(0,d*(13+1.2*stretch),d*(101+1.7*stretch))
    palm = lower@R(6+3*cos(t),-d*9,d*(6+3*sin(t-.84)))
    return upper,lower,palm
