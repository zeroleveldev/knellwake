"""Small rotation / interpolation maths used by every KNELLWAKE asset script.

Space: Blender world. +X = character right, +Y = character forward, +Z = up.
The glTF exporter maps that to Godot's +X right, -Z forward, +Y up.
Authoring angles are degrees: yaw + = turn right, pitch + = lean forward, roll + = lean right.
"""
import numpy as np

def v(*a): return np.array(a, float)
def norm(a):
    a = np.asarray(a, float); n = np.linalg.norm(a)
    return a / n if n > 1e-9 else a
def rx(d):
    c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array([[1,0,0],[0,c,-s],[0,s,c]], float)
def ry(d):
    c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array([[c,0,s],[0,1,0],[-s,0,c]], float)
def rz(d):
    c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array([[c,-s,0],[s,c,0],[0,0,1]], float)
def eul(yaw=0, pitch=0, roll=0): return rz(-yaw) @ rx(-pitch) @ ry(roll)
def cols(x, y, z): return np.array([x, y, z], float).T

def frame_y(y, zhint):
    """Rotation whose local Y is y and whose local Z is as close as possible to zhint."""
    y = norm(y); z = np.asarray(zhint, float); z = z - y * (z @ y)
    if np.linalg.norm(z) < 1e-5:
        z = v(0, 1, 0) if abs(y[1]) < .9 else v(0, 0, 1); z = z - y * (z @ y)
    z = norm(z); return cols(np.cross(y, z), y, z)

def m2q(m):
    """matrix -> quaternion (w,x,y,z)"""
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1) * 2; q = [s/4, (m[2,1]-m[1,2])/s, (m[0,2]-m[2,0])/s, (m[1,0]-m[0,1])/s]
    else:
        i = int(np.argmax(np.diag(m))); j, k = (i+1) % 3, (i+2) % 3
        s = np.sqrt(max(1e-12, 1 + m[i,i] - m[j,j] - m[k,k])) * 2
        q = [0.]*4; q[0] = (m[k,j]-m[j,k])/s; q[i+1] = s/4; q[j+1] = (m[j,i]+m[i,j])/s; q[k+1] = (m[k,i]+m[i,k])/s
    return norm(q)
def q2m(q):
    w, x, y, z = norm(q)
    return np.array([[1-2*(y*y+z*z), 2*(x*y-w*z), 2*(x*z+w*y)], [2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x)], [2*(x*z-w*y), 2*(y*z+w*x), 1-2*(x*x+y*y)]])
def rotvec(m):
    q = m2q(m)
    if q[0] < 0: q = -q
    s = np.linalg.norm(q[1:])
    return np.zeros(3) if s < 1e-9 else q[1:] / s * 2 * np.arctan2(s, q[0])
def expm(r):
    a = np.linalg.norm(r)
    if a < 1e-9: return np.eye(3)
    return q2m(np.concatenate([[np.cos(a/2)], np.sin(a/2) * r / a]))
def slerpm(a, b, t):
    if t <= 0: return a
    if t >= 1: return b
    return a @ expm(rotvec(a.T @ b) * t)
def align(a, b):
    """shortest rotation taking direction a to b"""
    a, b = norm(a), norm(b); c = np.cross(a, b); s = np.linalg.norm(c)
    if s < 1e-8: return np.eye(3)
    return expm(c / s * np.arctan2(s, a @ b))
def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def lerp(a, b, t): return a + (b - a) * t

def pchip(T, Y, t, periodic=0.0):
    """Monotone cubic interpolation: flows through keys, settles at extremes, never overshoots by itself.
    T (n,), Y (n,k) or (n,), t (m,). periodic = loop length or 0."""
    T = np.asarray(T, float); Y = np.asarray(Y, float); one = Y.ndim == 1
    if one: Y = Y[:, None]
    if len(T) == 1:
        r = np.repeat(Y, len(t), 0); return r[:, 0] if one else r
    if periodic:
        if T[-1] - T[0] > periodic - 1e-6: T, Y = T[:-1], Y[:-1]
        if len(T) == 1:
            r = np.repeat(Y, len(t), 0); return r[:, 0] if one else r
        n = len(T); reps = 2 if n < 3 else 1
        T = np.concatenate([T + periodic * i for i in range(-reps, reps + 1)]); Y = np.concatenate([Y] * (2 * reps + 1))
    h = np.diff(T)[:, None]; d = np.diff(Y, axis=0) / h; m = np.zeros_like(Y)
    if len(T) > 2:
        w1 = 2 * h[1:] + h[:-1]; w2 = h[1:] + 2 * h[:-1]; ok = d[:-1] * d[1:] > 0
        with np.errstate(divide='ignore', invalid='ignore'):
            hm = (w1 + w2) / (w1 / d[:-1] + w2 / d[1:])
        m[1:-1] = np.where(ok, hm, 0)
    t = np.clip(np.asarray(t, float), T[0], T[-1]); i = np.clip(np.searchsorted(T, t, 'right') - 1, 0, len(T) - 2)
    H = h[i]; u = ((t - T[i])[:, None]) / H
    r = Y[i]*(1+2*u)*(1-u)**2 + m[i]*H*u*(1-u)**2 + Y[i+1]*u*u*(3-2*u) + m[i+1]*H*u*u*(u-1)
    return r[:, 0] if one else r
