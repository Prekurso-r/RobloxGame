-- Rarity choreography runs on the casting client and is removed with the current reveal.
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Rarities = require(Shared.Config.Rarities)

local RevealEffects = {}
local TAU = math.pi*2
local WHITE = Color3.new(1,1,1)
local FX = {
	{ name="Faint Bubbles",    rings=1, segments=8, sparks=6,  rays=0, duration=0.65, kind="bubbles" },
	{ name="Green Crest",       rings=1, segments=10,sparks=9,  rays=0, duration=0.72, kind="bubbles" },
	{ name="Sapphire Ripple",   rings=2, segments=10,sparks=13, rays=0, duration=0.79, kind="diamonds" },
	{ name="Amethyst Bloom",    rings=2, segments=12,sparks=18, rays=4, duration=0.86, kind="diamonds" },
	{ name="Gilded Crown",      rings=2, segments=14,sparks=23, rays=5, duration=0.94, kind="crown" },
	{ name="Crimson Shockwave", rings=3, segments=14,sparks=26, rays=6, duration=1.03, kind="shockwave" },
	{ name="Divine Pillars",    rings=3, segments=16,sparks=29, rays=7, duration=1.14, kind="crown" },
	{ name="Star Chart",        rings=3, segments=16,sparks=33, rays=8, duration=1.23, kind="constellation" },
	{ name="Nebula Spiral",     rings=3, segments=18,sparks=35, rays=8, duration=1.32, kind="spiral" },
	{ name="Eternal Prism",     rings=4, segments=18,sparks=37, rays=9, duration=1.44, kind="prism" },
	{ name="Secret Event Horizon", rings=4, segments=20,sparks=40, rays=10, duration=1.57, kind="eclipse" },
}

local function element(parent, name, pose, size, color, alpha, ball)
	local part = Instance.new("Part")
	part.Name = name
	part.CFrame,part.Size,part.Color,part.Transparency = pose,size,color,alpha
	part.Material=Enum.Material.Neon
	part.Anchored=true
	part.CastShadow,part.CanCollide,part.CanQuery,part.CanTouch=false,false,false,false
	if ball then part.Shape=Enum.PartType.Ball end
	part.Parent=parent
	return part
end

local function fade(p: BasePart, secs: number, delaySeconds: number, goals)
	goals.Transparency=1
	TweenService:Create(p,TweenInfo.new(secs,Enum.EasingStyle.Quad,Enum.EasingDirection.Out,0,false,delaySeconds),goals):Play()
end

function RevealEffects.play(parent: Instance, rarityId: string, center: Vector3, size: Vector3, viewer: Vector3)
	local rarity = Rarities.byId[rarityId] or Rarities.list[1]
	local fx=FX[rarity.order]
	local primary=if rarityId=="Secret" then Color3.fromRGB(217,104,255) else rarity.color
	local pale=primary:Lerp(WHITE,0.60)
	local effects=Instance.new("Folder")
	effects.Name=fx.name
	effects:SetAttribute("Rarity",rarity.id)
	effects.Parent=parent
	local away=(viewer-center).Unit
	local radius=math.max(size.X,size.Y,size.Z)*0.34+0.7
	local depth=math.max(size.X,size.Z)*0.54+1.1
	local plane=CFrame.lookAt(center-away*depth,center)
	local rng=Random.new(math.floor(os.clock()*1e5)%999983)
	local function p(a,r,z)
		return plane*CFrame.new(math.cos(a)*r,math.sin(a)*r,z or 0)*CFrame.Angles(0,0,a)
	end
	for r=1,fx.rings do
		local start=(0.61+0.12*r)*radius
		local endAt=(1.15+0.12*r)*radius
		for k=1,fx.segments do
			local a=k/fx.segments*TAU + r*0.18
			local hue = if fx.kind=="prism" then Color3.fromHSV((k/fx.segments+r*0.14)%1,0.58,1)
				elseif fx.kind=="eclipse" and (r%2)==0 then Color3.fromRGB(49,27,80)
				elseif r%2==0 then pale else primary
			local width=radius*(if r==1 then 0.035 else 0.024)
			local segment=element(effects,"Ring Segment",p(a,start,-r*0.12),Vector3.new(width,radius*TAU/fx.segments*0.50,width),hue,0.16,false)
			fade(segment,fx.duration,r*0.085,{CFrame=p(a+(if fx.kind=="spiral" then 0.7 else 0.08),endAt,-r*0.16),
				Size=Vector3.new(width*0.45,radius*TAU/fx.segments*0.73,width)})
		end
	end
	for i=1,fx.sparks do
		local a=rng:NextNumber(0,TAU)
		local r0=rng:NextNumber(0.08,0.69)*radius
		local r1=rng:NextNumber(0.90,1.52)*radius
		local sparkSize=math.clamp(radius*rng:NextNumber(0.030,0.075),0.12,2.7)
		local tint=if i%4==0 then WHITE elseif i%2==0 then pale else primary
		local f0=p(a,r0,depth*0.27)
		local f1=p(a+(if fx.kind=="spiral" then 0.95 else i%2*0.35),r1,rng:NextNumber(-1.4,1.4))
		if fx.kind=="bubbles" then f1+=Vector3.new(0,radius*0.48,0) end
		local dims=Vector3.new(sparkSize,sparkSize*(if fx.kind=="shockwave" then 2.0 else 1.0),sparkSize)
		local spark=element(effects,"Reveal Spark",f0,dims,tint,0.13,fx.kind=="bubbles")
		fade(spark,fx.duration*rng:NextNumber(.72,1.10),rng:NextNumber(0,0.19),{CFrame=f1,Size=dims*(if fx.kind=="bubbles" then 1.45 else 0.44)})
	end
	for i=1,fx.rays do
		local a = i/math.max(fx.rays,1)*TAU - 0.37
		if fx.kind=="crown" then a=(i-1)/math.max(fx.rays-1,1)*1.65+0.75 end
		local stretch=radius*(if fx.kind=="crown" then 0.42 elseif fx.kind=="constellation" then 0.29 else 0.54)
		local ray=element(effects,if fx.kind=="constellation" then "Star Connection" else "Light Ray",p(a,radius*0.56),
			Vector3.new(stretch,radius*0.026,radius*0.025),if i%3==0 then WHITE else pale,0.33,false)
		fade(ray,fx.duration*0.85,0.16+i*0.017,{CFrame=p(a,radius*1.24),Size=Vector3.new(stretch*1.27,radius*0.017,0.08)})
	end
	task.delay(fx.duration+0.63,function() if effects.Parent then effects:Destroy() end end)
end

return RevealEffects
