-- The non-fish catches use the same weighted-palette, joint and loop format as the Blender library.
local Critters = require(script.Parent.Config.Critters)

local BrickCritters = {}
local compiled = {}
local TAU = math.pi * 2
local SAMPLES = 20
local P, DARK, LIGHT, F, F_DARK, F_LIGHT, BELLY = 1, 2, 3, 4, 5, 6, 7
local INK, WHITE, GLINT, GLOW, MOUTH, IVORY = 8, 9, 10, 11, 12, 13

local function hash(value: string): number
	local result = 0
	for i=1,#value do result = (result*31 + string.byte(value,i)) % 999983 end
	return result
end

local function make(critter)
	local name = string.lower(critter.name)
	local seed = hash(critter.id)
	local rng = Random.new(seed)
	local parts, joints, motions = {}, {}, {}
	local phase = rng:NextNumber(0, TAU)
	local stretch = rng:NextNumber(0.86, 1.15)
	local width = rng:NextNumber(0.86, 1.16)
	local function bolt(label, parent, x, y, z, role, side, step)
		table.insert(joints, {label, parent, x, y, z})
		table.insert(motions, {role, side or 1, step or 0})
		return #joints
	end
	local root = bolt("Swim", 0, 0, 0, 0, "float")
	local function block(label, joint, x, y, z, a, b, c, color, rot, relief, wedge)
		table.insert(parts, {name=label, joint=joint, color=color, position=Vector3.new(x,y,z), size=Vector3.new(a,b,c),
			rotation=rot or CFrame.identity,wedge=wedge==true,relief=relief==true})
	end
	local function beam(joint, label, first, last, thick, deep, color)
		local delta = last - first
		local axis = delta.Unit
		local normal = if math.abs(axis:Dot(Vector3.yAxis)) > 0.87 then Vector3.zAxis else Vector3.yAxis
		local z = axis:Cross(normal).Unit
		local y = z:Cross(axis)
		local at = (first + last) * 0.5
		block(label,joint,at.X,at.Y,at.Z,delta.Magnitude + 0.08,thick,deep,color,CFrame.fromMatrix(Vector3.zero,axis,y,z))
	end
	local function ridge(joint, x, y, z, a, b, c, color, yaw, incline)
		block("Faceted Ridge",joint,x,y,z,c,b,a,color,CFrame.Angles(0,math.rad(yaw),0)*CFrame.Angles(incline or 0,0,0),false,true)
	end
	local function topStuds(joint, x, y, z, cols, rows, spread, color)
		for col=1,cols do
			for row=1,rows do
				block("Square Stud", joint, x+(col-(cols+1)/2)*spread, y, z+(row-(rows+1)/2)*spread,
					spread*0.51,0.070,spread*0.52,color,nil,true)
			end
		end
	end
	local function eyes(joint, x, y, z, size, mantle)
		for _, side in {-1,1} do
			local zz = side*z
			local tilt = CFrame.Angles(0,math.rad(-side*16),0)
			block("Eye Socket",joint,x-0.09,y,zz,0.34,size*1.30,size*1.41,DARK,tilt)
			block("Eye White",joint,x+0.095,y,zz+side*0.09,0.15,size,size,WHITE,tilt)
			block("Pupil",joint,x+0.174,y-0.016,zz+side*0.13,0.06,size*0.59,size*0.57,INK,tilt)
			block("Eye Glint",joint,x+0.21,y+size*0.13,zz+side*0.15,0.044,size*0.21,size*0.22,GLINT,tilt,nil,true)
			block("Brow",joint,x+0.015,y+size*0.66,zz,0.22,0.10,size*1.30,if mantle then F_DARK else DARK,tilt)
		end
	end
	local function trim(joint, x, y, z, length, big)
		local tall = if big then 0.48 else 0.32
		for k=1,3 do
			local at = x+(k-2)*length*0.38
			local height = tall*((k==2 and 1.15) or 0.78)
			block("Crest Plate",joint,at,y+height*0.4,z,length*0.29,height,length*0.28,if k==2 then F_LIGHT else F,
				CFrame.Angles(0,math.rad((k-2)*13),math.rad(12)))
			block("Crest Cap",joint,at-0.03,y+height*0.89,z,length*0.18,0.13,length*0.17,F_LIGHT,nil,true)
		end
	end
	local function softPad(joint,x,y,z,s)
		block("Paddle",joint,x,y,z,s*1.02,0.26,s*0.65,F,CFrame.Angles(0,math.rad(12),0))
		block("Paddle Rib",joint,x,y+0.16,z,s*0.75,0.11,s*0.40,F_DARK,nil,true)
		topStuds(joint,x,y+0.21,z,2,1,0.19,F_LIGHT)
	end

	if critter.shape == "crab" then
		local tail = name:find("shrimp",1,true) or name:find("prawn",1,true) or name:find("lobster",1,true)
		local armored = name:find("colossus",1,true) or name:find("coloss",1,true) or name:find("mansion",1,true)
		local shellZ = width*0.92
		block("Armoured Carapace",root,-0.14,0,0,2.21*stretch,0.81,shellZ*2,P)
		block("Undershell",root,-0.05,-0.39,0,2.01*stretch,0.26,shellZ*1.70,BELLY)
		block("Shell Deck",root,-0.27,0.43,0,1.81*stretch,0.29,shellZ*1.73,DARK)
		block("Shell Cap",root,-0.36,0.63,0,1.41*stretch,0.20,shellZ*1.41,LIGHT)
		topStuds(root,-0.36,0.75,0,5,4,0.23,P)
		local head = bolt("Face",root,0.56,-0.12,0,"head")
		block("Face Plate",head,0.80,-0.07,0,0.79,0.56,shellZ*1.40,P)
		block("Mouth Rim",head,1.19,-0.22,0,0.14,0.14,shellZ*0.81,DARK)
		block("Mouth Recess",head,1.28,-0.24,0,0.09,0.087,shellZ*0.56,MOUTH)
		for _, side in {-1,1} do
			local z=side*shellZ*0.67
			block("Eye Stalk",head,0.82,0.34,z,0.19,0.61,0.23,DARK,CFrame.Angles(0,0,math.rad(-15)))
			ridge(root,-0.27,0.32,side*shellZ*0.77,1.45,0.40,0.55,F_DARK,if side>0 then 90 else -90)
		end
		eyes(head,0.91,0.68,shellZ*0.69,0.31,false)
		for _, side in {-1,1} do
			local label = if side>0 then "Right" else "Left"
			for i=1,(if armored then 4 else 3) do
				local x = 0.60 - (i-1)*0.47
				local p = Vector3.new(x,-0.23,side*shellZ*0.78)
				local k = Vector3.new(x-0.23,0.06,side*(shellZ+0.47+i*0.03))
				local t = Vector3.new(x-0.41,-0.61,side*(shellZ+0.88+i*0.045))
				local upper = bolt(label.." Leg "..i,root,p.X,p.Y,p.Z,"leg",side,i)
				local lower = bolt(label.." Leg Tip "..i,upper,k.X,k.Y,k.Z,"step",side,i)
				beam(upper,"Walking Leg",p,k,0.22,0.32,F)
				block("Knee Armour",upper,k.X,k.Y,k.Z,0.30,0.26,0.34,F_LIGHT)
				beam(lower,"Walking Leg",k,t,0.22,0.22,DARK)
				block("Tread Cap",lower,t.X,t.Y,t.Z,0.30,0.21,0.27,IVORY)
			end
			local arm = Vector3.new(0.68,-0.10,side*shellZ*0.76)
			local wrist = Vector3.new(1.39,0.00,side*(shellZ+0.51))
			local claw = bolt(label.." Claw",root,arm.X,arm.Y,arm.Z,"claw",side)
			local pincer = bolt(label.." Pincer",claw,wrist.X+0.22,wrist.Y,wrist.Z,"pincer",side)
			beam(claw,"Claw Arm",arm,wrist,0.36,0.41,F_DARK)
			block("Claw Palm",claw,wrist.X,wrist.Y,wrist.Z,0.83,0.57,0.72,F)
			block("Claw Saddle",claw,wrist.X-0.04,wrist.Y+0.32,wrist.Z,0.64,0.17,0.58,F_LIGHT)
			topStuds(claw,wrist.X-0.07,wrist.Y+0.42,wrist.Z,2,2,0.19,F)
			block("Claw Pincer",claw,wrist.X+0.55,0.11,wrist.Z+side*0.22,0.78,0.33,0.30,F,CFrame.Angles(0,side*0.23,0))
			block("Claw Pincer",pincer,wrist.X+0.55,-0.05,wrist.Z-side*0.22,0.74,0.28,0.29,F_LIGHT,CFrame.Angles(0,-side*0.18,0))
			block("Pincer Tip",pincer,wrist.X+0.91,-0.03,wrist.Z-side*0.15,0.18,0.24,0.24,IVORY)
		end
		if tail then
			local last = root
			for i=1,3 do
				local x = -0.9 - (i-1)*0.45
				local b=bolt("Tail Segment "..i,last,x,-0.12+i*0.01,0,"frill",1,i)
				block("Tail Plate",b,x-0.22,-0.12+i*0.01,0,0.71,0.46-i*0.065,1.53-i*0.31,F)
				topStuds(b,x-0.22,0.13-i*0.02,0,2,2,0.21,F_LIGHT)
				last=b
			end
			for _,side in {-1,1} do softPad(last,-2.23,-0.12,side*0.36,0.88) end
		else
			trim(root,-0.45,0.79,0,1.48,armored~=nil)
		end
	elseif critter.shape == "squid" then
		local jelly = name:find("jelly",1,true) ~= nil
		local round = name:find("octopus",1,true) or name:find("kraken",1,true) or jelly
		local h = (if jelly then 1.26 else 1.48)*stretch
		local w = (if round then 0.89 else 0.70)*width
		block("Bell",root,-0.35,0.35,0,1.74,h*0.80,w*1.98,P)
		block("Bell Crown",root,-0.48,h*0.83,0,1.27,0.34,w*1.47,LIGHT)
		topStuds(root,-0.47,h*0.83+0.19,0,5,4,0.21,P)
		block("Mantle Rim",root,-0.23,-0.10,0,1.89,0.28,w*2.10,F_DARK)
		block("Bell Plate",root,-0.62,0.48,0,1.60,0.63,w*1.73,DARK)
		local face=bolt("Face",root,0.34,0.11,0,"head")
		block("Face Plate",face,0.56,0.25,0,0.64,h*0.49,w*1.80,P)
		block("Mantle Cheek",face,0.74,-0.11,0,0.40,0.28,w*1.49,BELLY)
		block("Mouth Recess",face,0.96,-0.16,0,0.08,0.13,0.48,MOUTH)
		eyes(face,0.79,0.34,w*0.59,0.35,true)
		for _,side in {-1,1} do
			local label = if side==1 then "Right" else "Left"
			local fin = bolt(label.." Mantle Fin",root,-0.72,0.62,side*w*0.81,"fin",side)
			ridge(fin,-0.87,0.72,side*(w+0.17),0.66,0.71,0.64,F,if side>0 then 90 else -90)
			for i=1,4 do
				local base = Vector3.new(0.34-i*0.28,-0.23,side*w*(0.38+(i%2)*0.30))
				local middle = Vector3.new(base.X-(if jelly then 0.26 else 0.84),-0.58-i*0.085,side*(w+0.12+0.17*i))
				local tip = Vector3.new(middle.X-(if jelly then 0.30 else 0.77),middle.Y-0.24,side*(w+0.08+0.14*i))
				local arm = bolt(label.." Arm "..i,root,base.X,base.Y,base.Z,"arm",side,i)
				local bend = bolt(label.." Arm Tip "..i,arm,middle.X,middle.Y,middle.Z,"curl",side,i)
				beam(arm,"Tentacle",base,middle,0.24,0.28,F)
				beam(bend,"Tentacle",middle,tip,0.19,0.23,if i%2==0 then P else F_LIGHT)
				for n=1,2 do
					local cup=base:Lerp(middle,n/3)
					block("Arm Stud",arm,cup.X,cup.Y-0.13,cup.Z,0.15,0.085,0.16,BELLY,nil,true)
				end
				block("Tentacle Tip",bend,tip.X,tip.Y,tip.Z,0.21,0.21,0.24,if jelly then GLOW else F_LIGHT)
			end
		end
		if name:find("witch",1,true) then
			block("Brim",root,-0.44,1.36,0,1.85,0.17,1.50,INK)
			block("Stepped Hat",root,-0.59,1.67,0,0.96,0.6,0.85,F_DARK)
			block("Hat Band",root,-0.59,1.57,0,1.02,0.17,0.89,F)
			ridge(root,-0.75,2.04,0,0.77,0.65,0.58,INK,90)
		else
			trim(root,-0.48,h*0.83+0.18,0,1.15,round~=nil)
		end
	else
		local turtle = name:find("turtle",1,true) ~= nil
		local snail = name:find("snail",1,true) ~= nil
		local insect = name:find("bumblebee",1,true) ~= nil
		local shellY = if turtle or snail then 0.46 else 0.35
		local w = width*(if turtle then 0.91 else 0.75)
		block("Armoured Carapace",root,-0.15,-0.19,0,2.07*stretch,0.63,w*1.96,P)
		block("Belly Plate",root,-0.08,-0.52,0,1.92*stretch,0.23,w*1.65,BELLY)
		block("Shell",root,-0.37,shellY,0,1.73*stretch,0.87,w*1.82,F_DARK)
		block("Shell Deck",root,-0.37,shellY+0.38,0,1.47*stretch,0.37,w*1.52,P)
		block("Shell Cap",root,-0.48,shellY+0.65,0,1.05*stretch,0.26,w*1.15,F)
		topStuds(root,-0.46,shellY+0.80,0,4,3,0.23,F_LIGHT)
		local head=bolt("Face",root,0.55,-0.12,0,"head")
		block("Face Plate",head,0.87,0.01,0,1.0,0.58,w*1.47,P)
		block("Jaw",head,1.18,-0.24,0,0.57,0.26,w*1.28,BELLY)
		block("Muzzle Plate",head,1.32,0.01,0,0.38,0.30,w*1.12,LIGHT)
		block("Mouth Recess",head,1.53,-0.09,0,0.08,0.10,w*0.84,MOUTH)
		eyes(head,1.24,0.25,w*0.64,0.31,false)
		for _,side in {-1,1} do
			local label=if side>0 then "Right" else "Left"
			for i=1,3 do
				local x=0.44-(i-1)*0.52
				local plate=if i==2 then F_LIGHT else F
				block("Shell Panel",root,x,shellY+0.08,side*(w*0.86),0.42,0.48,0.32,plate,CFrame.Angles(side*.29,0,0))
				block("Shell Stud",root,x,shellY+0.06,side*(w*1.08),0.20,0.16,0.11,DARK,nil,true)
			end
			if snail then
				local b=bolt(label.." Antenna",head,0.91,0.24,side*w*0.49,"fin",side)
				local tip=Vector3.new(1.26,0.94,side*w*0.78)
				beam(b,"Antenna",Vector3.new(0.91,0.24,side*w*0.49),tip,0.12,0.13,F)
				local sensor=bolt(label.." Feeler Tip",b,tip.X,tip.Y-0.07,tip.Z,"curl",side,1)
				block("Feelers",sensor,tip.X,tip.Y,tip.Z,0.23,0.23,0.23,GLOW)
				local foot=bolt(label.." Foot Skirt",root,-0.24,-0.53,side*w*0.76,"leg",side,2)
				block("Paddle",foot,-0.17,-0.54,side*w*0.89,1.69,0.20,w*0.45,F_DARK)
				block("Foot Trim",foot,-0.20,-0.57,side*w*1.10,1.41,0.10,0.13,F_LIGHT,nil,true)
				for j=0,3 do
					local angle=j*math.pi/2
					block("Spiral Inlay",root,-0.43+math.cos(angle)*0.34,shellY+math.sin(angle)*0.33,side*w*0.99,
						0.54,0.12,0.085,if j%2==0 then F_LIGHT else F,CFrame.Angles(0,0,angle+math.pi/2))
				end
			else
				for i=1,2 do
					local x=0.56-(i-1)*1.14
					local b=bolt(label.." Paddle "..i,root,x,-0.27,side*w*0.67,"fin",side,i)
					softPad(b,x-0.16,-0.38,side*(w+0.32),if turtle then 0.87 else 0.72)
					if insect and i==1 then
						block("Wing Plate",b,-0.52,0.69,side*(w+0.46),0.88,0.15,0.77,IVORY,CFrame.Angles(side*0.32,0,-0.12))
					end
				end
			end
		end
		if turtle then
			local b=bolt("Tail",root,-0.97,-0.32,0,"frill")
			beam(b,"Tail Plate",Vector3.new(-0.97,-0.32,0),Vector3.new(-1.85,-0.59,0),0.26,0.32,F)
		end
		trim(root,-0.50,shellY+0.76,0,1.15,not snail)
	end

	local lo = Vector3.new(math.huge,math.huge,math.huge)
	local hi = -lo
	for _, part in parts do
		local h = part.size * 0.5
		local r,u,l = part.rotation.RightVector,part.rotation.UpVector,part.rotation.LookVector
		local radius = Vector3.new(math.abs(r.X)*h.X+math.abs(u.X)*h.Y+math.abs(l.X)*h.Z,
			math.abs(r.Y)*h.X+math.abs(u.Y)*h.Y+math.abs(l.Y)*h.Z,math.abs(r.Z)*h.X+math.abs(u.Z)*h.Y+math.abs(l.Z)*h.Z)
		local a,b=part.position-radius,part.position+radius
		lo=Vector3.new(math.min(lo.X,a.X),math.min(lo.Y,a.Y),math.min(lo.Z,a.Z))
		hi=Vector3.new(math.max(hi.X,b.X),math.max(hi.Y,b.Y),math.max(hi.Z,b.Z))
	end
	local center = (lo+hi)*0.5
	for _, part in parts do part.position -= center end
	for _, j in joints do j[3] -= center.X; j[4] -= center.Y; j[5] -= center.Z end

	local curves = table.create(#joints)
	local pace = rng:NextNumber(0.7,1.14)
	for i, m in motions do
		local role, side, k = m[1], m[2], m[3]
		local data = {{},{},{},{},{},{}}
		for n=1,SAMPLES do
			local p = (n-1)/SAMPLES*TAU + phase
			local t = p - k*0.45 + side*0.16
			local sx,sy,sz,rx,ry,rz=0,0,0,0,0,0
			if role=="float" then sy=0.10*math.sin(p); rx=0.08*math.cos(p); rz=0.062*math.sin(p*2+0.6)
			elseif role=="head" then ry=0.08*math.cos(p+0.7); rz=0.077*math.sin(p)
			elseif role=="leg" then rx=side*(0.14*math.sin(t)+0.08*math.sin(t*2)); ry=side*0.11*math.cos(t)
			elseif role=="step" then rx=side*0.18*math.sin(t-0.52); rz=0.10*math.cos(t)
			elseif role=="claw" then ry=side*0.17*math.sin(t); rz=0.11*math.cos(t)
			elseif role=="pincer" then ry=side*(0.075+0.14*math.sin(t+0.50)); rz=0.12*math.sin(t)
			elseif role=="arm" then rx=side*0.18*math.sin(t); rz=0.16*math.sin(t*2)*pace
			elseif role=="curl" then ry=side*0.22*math.sin(t-0.41); rz=0.12*math.cos(t+0.4)
			elseif role=="fin" then rx=side*(0.27*math.sin(t)+0.09*math.sin(t*2)); ry=side*0.052*math.cos(t)
			else ry=0.22*math.sin(t); rz=0.09*math.cos(t) end
			data[1][n],data[2][n],data[3][n],data[4][n],data[5][n],data[6][n]=sx,sy,sz,rx*pace,ry*pace,rz*pace
		end
		curves[i]=data
	end
	return {name=critter.name.." idle",period=rng:NextNumber(2.7,6.0),parts=parts,joints=joints,curves=curves,extent=hi-lo}
end

function BrickCritters.get(id: string)
	if compiled[id] then return compiled[id] end
	local c = Critters.byId[id]
	if not c or (c.shape~="crab" and c.shape~="squid" and c.shape~="blob") then return nil end
	local result=make(c)
	compiled[id]=result
	return result
end

return BrickCritters
