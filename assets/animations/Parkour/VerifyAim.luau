-- Run in Studio edit mode. Uses a temporary R15 and leaves the sequences untouched.
local rig=game.Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"),Enum.HumanoidRigType.R15)
rig.HumanoidRootPart.Anchored=true rig:PivotTo(CFrame.new(0,800,0)) rig.Parent=workspace
local out={}
local ok,msg=pcall(function()
local folder=game.ReplicatedStorage.Combat.Animations.Parkour
local animator=rig.Humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator",rig.Humanoid)
local function chain(side)
    local cf=CFrame.identity
    for _,n in {"Root","Waist",side.."Shoulder",side.."Elbow",side.."Wrist"} do
        local j=rig:FindFirstChild(n,true)
        cf=cf*j.C0*j.Transform*j.C1:Inverse()
    end
    return cf
end
local function play(seq)
    local obj=Instance.new("Animation")
    obj.AnimationId=game:GetService("AnimationClipProvider"):RegisterAnimationClip(seq)
    local track=animator:LoadAnimation(obj)
    for i=1,60 do if track.Length>0 then break end task.wait(.03) end
    assert(track.Length>0 and track.Looped and track.Priority==Enum.AnimationPriority.Action)
    track:Play(0)
    animator:StepAnimations(0)
    return track
end
local function stop(track)
    track:Stop(0)
    animator:StepAnimations(0)
    track:Destroy()
end
local hang=play(folder.LedgeHangIdle)
local baseline={Left=chain("Left"),Right=chain("Right")}
stop(hang)
for _,side in {"Left","Right"} do
    local grip=if side=="Left" then "Right" else "Left"
    local seq=folder["LedgeAim"..side]
    local track=play(seq)
    local lock,aim=chain(grip),chain(side)
    local move,ang,sway,wraps=0,0,0,0
    local previous=track.TimePosition
    assert(#seq:GetKeyframes()==37 and aim.Position.X*(if side=="Left" then -1 else 1)>2 and aim.Position.Z>1)
    -- Cross the second boundary even when track length rounds above 1.2.
    for i=1,145 do
        animator:StepAnimations(1/60)
        if track.TimePosition<previous then wraps+=1 end
        previous=track.TimePosition
        local now=chain(grip)
        move=math.max(move,(now.Position-lock.Position).Magnitude)
        ang=math.max(ang,(now.XVector-lock.XVector).Magnitude,(now.YVector-lock.YVector).Magnitude)
        sway=math.max(sway,(chain(side).Position-aim.Position).Magnitude)
    end
    out[side]={wraps=wraps,posDrift=move,axisDrift=ang,aimSway=sway,aim=tostring(aim.Position),hold=tostring(lock.Position),idleDelta=(lock.Position-baseline[grip].Position).Magnitude,keys=#seq:GetKeyframes(),duration=track.Length,looped=track.Looped,priority=track.Priority.Name}
    stop(track)
    assert(wraps>=2 and move==0 and ang==0 and sway>.01 and sway<.1 and math.abs(out[side].duration-1.2)<1e-5,side.." grip or loop regression")
end
end)
rig:Destroy() game:GetService("ChangeHistoryService"):SetWaypoint("Check R15 aim playback")
assert(ok,tostring(msg))
return out
