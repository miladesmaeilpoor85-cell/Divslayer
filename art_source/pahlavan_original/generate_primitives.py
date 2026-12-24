from pathlib import Path
# Original source authored from native primitive parameters only. Old model
# queried for pivot/bounds interface; no mesh, material or texture copied.
colors={
 'TealArmor':(.065,.31,.32,1), 'DeepTeal':(.035,.16,.18,1),
 'Bronze':(.67,.41,.16,1), 'Gold':(.93,.65,.25,1),
 'RedSash':(.65,.10,.12,1), 'Leather':(.16,.095,.07,1),
 'Skin':(.68,.42,.26,1), 'DarkHair':(.11,.07,.045,1), 'Eyes':(.055,.035,.025,1),
}
resources=[]; nodes=[]; meshes={}
def fmt(x):return str(round(x,6))
def vec(vals):return 'Vector3('+', '.join(map(fmt,vals))+')'
for key,color in colors.items():
 resources.append(f'[sub_resource type="StandardMaterial3D" id="Material_{key}"]\nalbedo_color = Color({", ".join(map(fmt,color))})\nroughness = 0.72\nmetallic = {0.3 if key in ("Bronze","Gold") else 0.0}\n')
def mesh(name,typ,mat,**props):
 key=(typ,mat,tuple(sorted(props.items())))
 if key not in meshes:
  mid='Mesh_'+str(len(meshes)+1);meshes[key]=mid
  lines=[f'[sub_resource type="{typ}" id="{mid}"]',f'material = SubResource("Material_{mat}")']
  for k,v in props.items():lines.append(f'{k} = {vec(v) if isinstance(v,tuple) else fmt(v)}')
  resources.append('\n'.join(lines)+'\n')
 return meshes[key]
def pivot(name,parent,pos):
 nodes.append(f'[node name="{name}" type="Node3D" parent="{parent}"]\nposition = {vec(pos)}\n')
def part(name,parent,pos,typ,mat,rotation=None,scale=None,**props):
 mid=mesh(name,typ,mat,**props);lines=[f'[node name="{name}" type="MeshInstance3D" parent="{parent}"]',f'position = {vec(pos)}',f'mesh = SubResource("{mid}")']
 if rotation:lines.append('rotation_degrees = '+vec(rotation))
 if scale:lines.append('scale = '+vec(scale))
 nodes.append('\n'.join(lines)+'\n')
def box(name,parent,pos,size,mat,rotation=None):part(name,parent,pos,'BoxMesh',mat,rotation,size=size)
def cyl(name,parent,pos,top,bottom,height,mat,rotation=None,scale=None,segments=12):part(name,parent,pos,'CylinderMesh',mat,rotation,scale,top_radius=top,bottom_radius=bottom,height=height,radial_segments=segments,rings=1)
def sphere(name,parent,pos,radius,height,mat,scale=None):part(name,parent,pos,'SphereMesh',mat,scale=scale,radius=radius,height=height,radial_segments=12,rings=6)
# Torso and head: compact Sasanian-inspired layered lamellar cuirass, geometric
# chest ornament, gilded cap and striking red waist sash. Front faces +Z.
pivot('Torso','.',(0,0,0))
cyl('Cuirass','Torso',(0,1.22,0),.33,.25,.58,'TealArmor',scale=(1,1,.65),segments=8)
box('BronzeChestPlate','Torso',(0,1.33,.204),(.42,.28,.085),'Bronze')
box('TealChestInset','Torso',(0,1.35,.258),(.28,.18,.036),'DeepTeal')
box('CentralSunMotif','Torso',(0,1.35,.286),(.115,.115,.029),'Gold',rotation=(0,0,45))
for j,y in enumerate((1.10,1.02)):
 box('LamellarBand'+str(j),'Torso',(0,y,.19),(.43,.055,.07),'Bronze')
box('WaistSash','Torso',(0,.955,.03),(.51,.16,.40),'RedSash')
box('SashTail','Torso',(.16,.76,.207),(.13,.28,.055),'RedSash',rotation=(0,0,-12))
cyl('BeltBoss','Torso',(0,.955,.248),.08,.08,.07,'Gold',rotation=(90,0,0),segments=8)
# Collar, face and bronze cap with distinctive flared teal crest.
cyl('Collar','Torso',(0,1.55,0),.145,.19,.12,'Gold',scale=(1,1,.75))
sphere('Face','Torso',(0,1.70,.022),.155,.30,'Skin',scale=(1,1,.86))
box('Beard','Torso',(0,1.615,.125),(.17,.14,.065),'DarkHair')
for s,sign in [('R',-1),('L',1)]:
 box('Eye'+s,'Torso',(sign*.051,1.72,.158),(.038,.019,.016),'Eyes')
box('NoseGuard','Torso',(0,1.74,.178),(.034,.12,.038),'Bronze')
cyl('HelmetRim','Torso',(0,1.82,.012),.177,.179,.065,'Gold',scale=(1,1,.88),segments=12)
cyl('HelmetCrown','Torso',(0,1.925,.012),.075,.174,.18,'Bronze',scale=(1,1,.88),segments=12)
box('Crest','Torso',(0,2.035,.004),(.085,.075,.22),'TealArmor',rotation=(0,0,0))
# Articulation uses the old public rig interface (shoulder/hip pivots) only.
for s,sign in [('R',-1),('L',1)]:
 arm='Arm'+s; pivot(arm,'.',(sign*.31,1.44,0))
 sphere('Pauldron',arm,(sign*.075,-.02,0),.17,.23,'Bronze',scale=(1,1,.91))
 box('ShoulderInlay',arm,(sign*.115,-.045,.129),(.135,.115,.045),'TealArmor')
 cyl('UpperSleeve',arm,(sign*.092,-.20,0),.102,.085,.29,'TealArmor',rotation=(0,0,sign*-12),scale=(1,1,.92),segments=8)
 cyl('Bracer',arm,(sign*.145,-.405,.027),.092,.075,.24,'Bronze',rotation=(0,0,sign*-8),scale=(1,1,.9),segments=8)
 box('BracerInset',arm,(sign*.145,-.40,.11),(.11,.14,.045),'DeepTeal')
 sphere('Hand',arm,(sign*.16,-.545,.07),.077,.15,'Leather',scale=(1,1,.9))
 leg='Leg'+s;pivot(leg,'.',(sign*.15,.89,0))
 cyl('Thigh',leg,(0,-.17,0),.129,.105,.36,'DeepTeal',scale=(1,1,.9),segments=8)
 box('KneePlate',leg,(0,-.35,.085),(.205,.17,.13),'Bronze')
 cyl('Greave',leg,(0,-.56,.002),.101,.086,.36,'Bronze',scale=(1,1,.9),segments=8)
 box('GreaveInset',leg,(0,-.55,.092),(.12,.22,.038),'TealArmor')
 box('Boot',leg,(0,-.78,.055),(.235,.18,.35),'Leather')
 box('BootToeBand',leg,(0,-.797,.2),(.235,.11,.06),'Gold')
content='[gd_scene load_steps='+str(len(resources)+1)+' format=3]\n\n'+'\n'.join(resources)+'\n[node name="PahlavanOriginal" type="Node3D"]\n\n'+'\n'.join(nodes)
Path('art_source/pahlavan_original/pahlavan_primitives.tscn').write_text(content)
print('materials',len(colors),'unique primitive meshes',len(meshes),'mesh instances',sum('MeshInstance3D' in n for n in nodes))
