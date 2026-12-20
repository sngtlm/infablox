--!strict
-- Edit mode. Measure the R15 joint chains without changing the character or rails in the place.
local folder = game.ReplicatedStorage.Combat.Animations.RailSlide
local boost = folder.RailSlideBoost
local keys = boost:GetKeyframes()
table.sort(keys, function(a, b) return a.Time < b.Time end)
assert(#keys == 31 and keys[1].Time == 0 and keys[31].Time == 1)
for i, key in keys do
    assert(math.abs(key.Time - (i-1)/30) < 1e-6 and #key:GetDescendants() == 16)
end
for _, p in keys[1]:GetDescendants() do
    local last = keys[31]:FindFirstChild(p.Name, true)
    assert(p:IsA("Pose") and last and last:IsA("Pose") and p.CFrame == last.CFrame, p.Name)
end

local rig = game.Players:CreateHumanoidModelFromDescriptionAsync(
    Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
local ok, result = pcall(function()
    local root = rig:WaitForChild("HumanoidRootPart") :: BasePart
    local humanoid = assert(rig:FindFirstChildOfClass("Humanoid"))
    root.Anchored = true
    rig:PivotTo(CFrame.new(0, 850, 0))
    rig.Parent = workspace
    local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
    local function play(seq: KeyframeSequence)
        local anim = Instance.new("Animation")
        anim.AnimationId = game:GetService("AnimationClipProvider"):RegisterAnimationClip(seq)
        local track = animator:LoadAnimation(anim)
        for _ = 1, 60 do
            if track.Length > 0 then break end
            task.wait(.03)
        end
        assert(track.Length > 0 and track.Looped and track.Priority == Enum.AnimationPriority.Action)
        track:Play(0)
        animator:StepAnimations(0)
        anim:Destroy()
        return track
    end
    local function chain(joints: {string})
        local cf = CFrame.identity
        for _, n in joints do
            local j = rig:FindFirstChild(n, true)
            if j and j:IsA("AnimationConstraint") then
                cf = cf * assert(j.Attachment0).CFrame * j.Transform * assert(j.Attachment1).CFrame:Inverse()
            else
                assert(j and j:IsA("Motor6D"), n)
                cf = cf * j.C0 * j.Transform * j.C1:Inverse()
            end
        end
        return cf
    end
    local function boot(side: string)
        return chain({"Root", side.."Hip", side.."Knee", side.."Ankle"})
    end
    local function hand(side: string)
        return chain({"Root", "Waist", side.."Shoulder", side.."Elbow", side.."Wrist"})
    end
    local ride = play(folder.RailSlideLoop)
    local baseline = {Left = boot("Left"), Right = boot("Right")}
    ride:Stop(0)
    animator:StepAnimations(0)
    ride:Destroy()
    local track = play(boost)
    assert(track.Length == 1)
    local start = {Left = boot("Left"), Right = boot("Right")}
    local initialHand = hand("Right")
    local drift, delta, axes, wraps, vibration = 0, 0, 0, 0, 0
    local minClearance = math.huge
    for i = 0, 241 do
        if i > 0 then
            local previous = track.TimePosition
            animator:StepAnimations(1/120)
            if track.TimePosition < previous then wraps += 1 end
        end
        for _, side in {"Left", "Right"} do
            local cf = boot(side)
            drift = math.max(drift, (cf.Position-start[side].Position).Magnitude)
            delta = math.max(delta, (cf.Position-baseline[side].Position).Magnitude)
            axes = math.max(axes, (cf.XVector-baseline[side].XVector).Magnitude,
                (cf.YVector-baseline[side].YVector).Magnitude)
            -- Root height over the top of the wire, as in the grind controller.
            local size = (rig:FindFirstChild(side.."Foot") :: BasePart).Size
            local half = .5 * (math.abs(cf.XVector.Y)*size.X + math.abs(cf.YVector.Y)*size.Y
                + math.abs(cf.ZVector.Y)*size.Z)
            minClearance = math.min(minClearance, humanoid.HipHeight + root.Size.Y*.5 + .08 + cf.Y - half)
            local palm = hand(side)
            assert(palm.Position.Z > 0 and -palm.UpVector.Z > .95, side.." thrust direction")
        end
        vibration = math.max(vibration, (hand("Right").Position-initialHand.Position).Magnitude)
    end
    assert(wraps == 2 and drift <= .0004 and delta <= .0004 and axes <= .0004)
    assert(vibration > .001 and vibration < .2 and minClearance >= 0)
    track:Stop(0)
    track:Destroy()
    return {cycles=wraps, bootDrift=drift, rideDelta=delta, axisDelta=axes,
        handTravel=vibration, minClearance=minClearance, spacing=(start.Left.Position-start.Right.Position).Magnitude}
end)
rig:Destroy()
assert(ok, tostring(result))
return result
