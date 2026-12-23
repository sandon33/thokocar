import bpy as b, math, os
if not b.app.background:
 raise RuntimeError("Run in a fresh Blender background process only")
b.ops.wm.read_factory_settings(use_empty=True)
def mat(name, color):
 m=b.data.materials.new(name)
 m.use_nodes=True
 shader=next(n for n in m.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
 shader.inputs["Base Color"].default_value=(*color,1)
 shader.inputs["Roughness"].default_value=0.42
 m.diffuse_color=(*color,1)
 return m
paint=mat("Paint",(1,.12,.03))
black=mat("Rubber",(.012,.019,.036))
steel=mat("Steel",(.085,.135,.19))
white=mat("Ivory",(.95,.92,.8))
light=mat("Light",(.13,.98,1))
def part(name,p,d,m,r=.045,shape="box"):
 if shape=="box": b.ops.mesh.primitive_cube_add(size=1)
 elif shape=="wheel": b.ops.mesh.primitive_cylinder_add(vertices=20,rotation=(0,math.pi/2,0))
 else: b.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10)
 o=b.context.object
 o.name=name
 o.location=p
 b.ops.object.transform_apply(location=False,rotation=True,scale=False)
 o.dimensions=d
 b.ops.object.transform_apply(location=False,rotation=False,scale=True)
 o.data.materials.append(m)
 if shape!="ball":
  mod=o.modifiers.new("Chamfer","BEVEL")
  mod.width=r
  mod.segments=2
  mod.harden_normals=True
 else: b.ops.object.shade_smooth()
 return o
part("Frame",(0,0,.31),(1.36,2.46,.28),black,.10)
part("Chassis",(0,0,.54),(1.23,2.25,.44),paint,.16)
part("Nose",(0,.79,.76),(1.1,.81,.24),paint,.09).rotation_euler.x=-.19
part("Stripe",(0,.79,.886),(.21,.72,.018),white,.005).rotation_euler.x=-.19
part("Bumper",(0,1.21,.36),(1.62,.21,.23),steel,.075)
part("Seat",(0,-.33,.94),(.77,.22,.8),black,.1)
part("Suit",(0,-.08,1.04),(.66,.52,.68),steel,.12)
part("Helmet",(0,-.06,1.57),(.92,.86,.84),paint,0,"ball")
part("Visor",(0,.08,1.59),(.95,.81,.5),black,0,"ball")
part("Glass",(0,.13,1.61),(.88,.76,.34),light,0,"ball")
part("Deck",(0,-.86,.78),(1.23,.59,.22),steel)
part("RearWing",(0,-1.1,1.08),(1.84,.34,.12),paint)
for side in (-1,1):
 part("Fin",(side*.53,-.9,1.02),(.14,.42,.62),black).rotation_euler.x=.22
 part("Charge",(side*.53,-1.15,1.25),(.12,.08,.12),light,.02)
 part("Headlamp",(side*.37,1.15,.66),(.31,.09,.15),white)
 part("Booster",(side*.36,-1.15,.55),(.46,.32,.32),black)
 part("Jet",(side*.36,-1.32,.55),(.31,.03,.17),light,.01)
 part("Arm",(side*.38,.22,1.05),(.21,.63,.21),paint,.085)
 part("Pod",(side*.74,0,.5),(.39,.8,.38),paint,.09)
 for y in (-.82,.82):
  wheel=part(("Front" if y>0 else "Rear")+("L" if side<0 else "R"),(side*.83,y,.37),(.42,.74,.74),black,.065,"wheel")
  for i,(x,size,m) in enumerate([(.21,.49,steel),(.235,.35,white),(.26,.22,black)]):
   hub=part("Rim",(side*x,0,0),(.05,size,size),m,.016,"wheel")
   hub.parent=wheel
  mark=part("Bolt",(side*.27,0,.14),(.045,.055,.08),paint,.01)
  mark.parent=wheel
for o in b.context.scene.objects:
 assert not o.data.validate() and min(o.scale)>.99
os.makedirs('assets/models',exist_ok=True)
b.ops.export_scene.gltf(filepath=os.path.abspath('assets/models/kart.glb'),export_format="GLB",export_apply=True)
