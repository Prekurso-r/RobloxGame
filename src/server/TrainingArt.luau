-- A studded, faceted sandbag, shock mount and heavy training frame.
local StudStyle = require(game:GetService("ReplicatedStorage").Shared.StudStyle)

local TrainingArt = {}
local STEEL = Color3.fromRGB(53, 73, 91)
local METAL = Color3.fromRGB(125, 152, 168)
local INK = Color3.fromRGB(33, 43, 51)
local BRASS = Color3.fromRGB(240, 181, 71)
local PAD = Color3.fromRGB(70, 77, 85)

local function block(parent, name, size, frame, color, studs, solid)
	local p = StudStyle.block({name=name,size=size,cframe=frame,color=color,parent=parent,studs=studs,canCollide=solid == true})
	p.CanQuery = true
	p.CanTouch = false
	p.CastShadow = size.Magnitude > 1.15
	return p
end

local function beam(parent, frame, name, a, b, depth, width, color)
	local direction = b - a
	local axis = direction.Unit
	local frameLocal = CFrame.fromMatrix((a+b)*0.5, axis, (Vector3.zAxis:Cross(axis)).Unit)
	return block(parent, name, Vector3.new(direction.Magnitude+0.17, depth, width), frame*frameLocal, color, true)
end

function TrainingArt.stand(parent: Instance, frame: CFrame)
	local function at(name, size, x, y, z, color, studs, solid)
		return block(parent, name, size, frame*CFrame.new(x,y,z), color, studs, solid)
	end
	at("Foundation", Vector3.new(10.3,0.48,9.5),0,0.13,1.65,INK,true,true)
	at("Deck Plate", Vector3.new(9.85,0.31,9.05),0,0.44,1.66,STEEL,true,true)
	at("Training Mat", Vector3.new(6.1,0.10,3.2),0,0.64,-2.20,PAD,true)
	for _, sign in {-1,1} do
		local x = sign * 4.05
		at("Anchored Foot", Vector3.new(1.65,0.46,2.9),x,0.77,3.5,METAL,true)
		at("Leg Sleeve", Vector3.new(1.32,2.28,1.48),x,1.60,3.5,INK,true)
		at("Upright", Vector3.new(0.91,10.5,1.04),x,6.27,3.5,STEEL,true,true)
		at("Upright Face", Vector3.new(0.65,7.6,0.12),x,6.10,2.92,METAL,false)
		at("Mount Collar", Vector3.new(1.28,0.46,1.4),x,10.66,3.5,BRASS,true)
		at("Mount Cap", Vector3.new(1.39,0.26,1.52),x,11.10,3.5,INK,true)
		beam(parent, frame, "Diagonal Brace", Vector3.new(x,8.60,3.48),Vector3.new(x*0.54,11.35,3.48),0.44,0.75,METAL)
		for i=0,3 do
			at("Anchor Bolt",Vector3.new(0.22,0.20,0.22),x+(i%2-0.5)*1.08,1.05,2.78+(i//2)*1.4,BRASS,false)
		end
		for k=0,3 do
			at("Hazard Insert",Vector3.new(0.31,0.06,0.44),x+(k-1.5)*0.34,0.64,-2.64+k*0.28,BRASS,false)
		end
	end
	at("Crossbeam",Vector3.new(9.65,0.89,1.38),0,11.5,3.5,STEEL,true)
	at("Cantilever",Vector3.new(1.24,0.87,4.93),0,11.47,1.47,STEEL,true)
	at("Brace Plate",Vector3.new(2.96,0.26,1.19),0,11.98,3.5,BRASS,true)
	at("Bearing Block",Vector3.new(1.14,0.69,1.14),0,11.23,0,INK,true)
	at("Axle Cover",Vector3.new(1.34,0.18,1.26),0,10.98,0,METAL,true)
	at("Number Board",Vector3.new(6.0,1.58,0.42),0,13.35,2.40,INK,true)
	at("Number Board Rim",Vector3.new(6.2,0.19,0.47),0,14.17,2.40,BRASS,true)
end

function TrainingArt.bag(parent: Instance, frame: CFrame, color: Color3, level: number): Model
	local model = Instance.new("Model")
	model.Name = "Bag"
	local w = math.min(1.55, 1 + 0.009 * level)
	local lighter = color:Lerp(Color3.new(1,1,1),0.16)
	local darker = color:Lerp(INK,0.35)
	local function at(name, size, x, y, z, paint, studs, yaw)
		return block(model,name,Vector3.new(size.X*w,size.Y,size.Z*w),frame*CFrame.new(x*w,y,z*w)*CFrame.Angles(0,yaw or 0,0),paint,studs)
	end
	local pivot = at("Suspension pivot",Vector3.new(0.12,0.12,0.12),0,0,0,INK,false)
	pivot.Transparency, pivot.CanQuery = 1, false
	model.PrimaryPart = pivot
	for i=0,2 do
		at("Link "..i,Vector3.new(0.32,0.45,0.26),0,-0.29-i*0.33,0,if i==1 then METAL else INK,false,i*math.pi/3)
	end
	at("Swivel",Vector3.new(0.82,0.24,0.83),0,-1.18,0,BRASS,true)
	for _, y in {-1.48,-6.96} do
		at("End Plate",Vector3.new(2.69,0.28,2.48),0,y,0,INK,true)
		at("Trim Band",Vector3.new(2.87,0.16,2.65),0,y+(if y > -4 then -0.19 else 0.19),0,BRASS,false)
	end
	for _, y in {-2.55,-4.20,-5.85} do
		at("Leather Core",Vector3.new(2.76,1.60,2.54),0,y,0,color,true)
		for _, side in {-1,1} do
			at("Side Gusset",Vector3.new(0.45,1.51,1.85),side*1.38,y,0,darker,true)
			for _, z in {-1,1} do
				at("Folded Corner",Vector3.new(0.54,1.51,0.68),side*1.22,y,z*0.98,lighter,true,side*z*math.rad(35))
			end
		end
	end
	for _, y in {-3.36,-5.03} do at("Belt Seam",Vector3.new(3.02,0.13,2.63),0,y,0,darker,false) end
	for _, side in {-1,1} do
		at("Reinforced Stitching",Vector3.new(0.12,4.82,0.13),side*1.02,-4.20,-1.29,INK,false)
		for row=0,8 do at("Square Stitch",Vector3.new(0.15,0.13,0.12),side*1.02,-2.12-row*0.50,-1.36,BRASS,false) end
	end
	at("Impact Pad",Vector3.new(1.51,1.42,0.16),0,-4.13,-1.32,darker,true)
	at("Impact Badge",Vector3.new(0.72,0.82,0.09),0,-4.12,-1.41,BRASS,false)
	at("Impact Badge Inset",Vector3.new(0.29,0.46,0.06),0,-4.12,-1.47,INK,false)
	model.Parent = parent
	return model
end

return TrainingArt
