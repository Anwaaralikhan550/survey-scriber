import sys
sys.path.insert(0, 'E:/survey-scriber/tool/valuation_bank')
from bankkeys import add

INSP = 'The roof surfaces were inspected from ground level using binoculars where necessary to supplement the visual assessment.'
R = [
 # pitched roof
 ('val_pitched_roof','LEGACY_COVERING','The main roof is of pitched construction, covered with {MATERIALS} materials, which is a typical covering for a property of this age and construction type.'),
 ('val_pitched_roof','LEGACY_COVERING_INSPECTED',INSP),
 ('val_pitched_roof','PARTIAL_VIEW','Only a partial view of the roof was possible from ground level due to the height and configuration of the building.'),
 ('val_pitched_roof','PARTIAL_VIEW_SCAFFOLD','A more detailed inspection from a scaffold or elevated platform may reveal additional defects not visible from the ground.'),
 ('val_pitched_roof','PARTIAL_VIEW_SPECIALIST',"A specialist roofing inspection should be considered as part of the property's ongoing maintenance regime."),
 ('val_pitched_roof','VISIBILITY','The visibility from ground level was {VISIBILITY}.'),
 ('val_pitched_roof','VENTILATION','Roof ventilation is provided and appears {VENTILATION}.'),
 # flat roof
 ('val_flat_roof','LEGACY_COVERING','The flat roof covering is of {MATERIALS} construction.'),
 ('val_flat_roof','LEGACY_LIFESPAN','Flat roof coverings have a comparatively limited serviceable lifespan and require regular maintenance checks.'),
 ('val_flat_roof','LEGACY_REPAIRS','Even where the general condition may appear satisfactory, repairs or replacement should be anticipated in the future.'),
 # other roof
 ('val_other_roof','LEGACY_COVERING','The secondary roof is covered with {MATERIALS} materials, which is consistent with the original building specification for a property of this age and type.'),
 ('val_other_roof','LEGACY_COVERING_NAMED','{NAME} is covered with {MATERIALS} materials, which is consistent with the original building specification for a property of this age and type.'),
 ('val_other_roof','LEGACY_COVERING_INSPECTED',INSP),
 ('val_other_roof','PARTIAL_VIEW','Only a partial view of the secondary roof was possible from ground level due to the height and configuration of the building.'),
 ('val_other_roof','PARTIAL_VIEW_ELEVATED','A more detailed inspection from an elevated position may reveal additional defects not visible from the ground.'),
 ('val_other_roof','VENTILATION','Roof ventilation to the secondary roof is provided and appears {VENTILATION}.'),
 # walls
 ('val_walls_type','LEGACY_WALLS','The principal external walls comprise {MATERIALS} construction, which is consistent with the original building specification for a property of this age and type.'),
 ('val_walls_type','THICKNESS','The measured wall thickness is approximately {THICKNESS}, which is consistent with the identified construction type.'),
 ('val_walls_type','MOVEMENT_EXAMINED','A careful examination was made of all accessible wall surfaces for evidence of structural movement, including cracking, distortion, bulging, or displacement of masonry.'),
 ('val_walls_type','MOVEMENT_NOTED','Evidence of building movement was noted: {MOVEMENT}.'),
 ('val_walls_type','MOVEMENT_CONSISTENT','So far as can be seen from this single inspection, the movement appears to be generally consistent with properties of this age and type of construction.'),
 ('val_walls_type','FURTHER_MOVEMENT_RISK','There is considered to be a risk of further progressive movement.'),
 ('val_walls_type','FURTHER_MOVEMENT_ENGINEER',"A specialist structural engineer's report is strongly recommended before exchange of contracts to assess the significance of the movement and advise on any necessary remedial measures."),
 # wall tie
 ('val_wall_tie_corrosion','EVIDENCE','Evidence of wall tie corrosion was noted during the inspection, as indicated by horizontal cracking in the mortar bed joints at regular intervals.'),
 ('val_wall_tie_corrosion','SERIOUS','This is a potentially serious structural defect which, if left untreated, may compromise the structural integrity of the external wall leaves.'),
 ('val_wall_tie_corrosion','SPECIALIST','A specialist survey by a qualified wall tie specialist is strongly recommended before exchange of contracts to assess the extent of the corrosion and advise on remedial measures.'),
 # floors (legacy ticks)
 ('val_floor_ext','LEGACY_GROUND_FLOOR','The ground floor is of {MATERIALS} construction.'),
 ('val_floor_ext','LEGACY_GROUND_FLOOR_COVERINGS','The floor coverings were not lifted during the inspection, and the condition of the floor structure could only be assessed from the general feel and level of the floors when walked upon.'),
 ('val_floor_ext','LEGACY_UPPER_FLOORS','The upper floors are of {MATERIALS} construction.'),
 ('val_floor_ext','LEGACY_UPPER_FLOORS_DEFLECTION','No significant deflection or unevenness was noted when the floors were walked upon during the inspection.'),
 # sub-floor vents
 ('val_sub_floor_vents','ADEQUATE','Sub-floor ventilation is provided by airbricks at appropriate intervals and appears adequate for the size and configuration of the property.'),
 ('val_sub_floor_vents','ADEQUATE_ESSENTIAL','Adequate ventilation is essential to prevent the build-up of moisture beneath the floor, which can lead to timber decay and fungal attack.'),
 ('val_sub_floor_vents','INADEQUATE','Sub-floor ventilation appears inadequate for the size and configuration of the property.'),
 ('val_sub_floor_vents','INADEQUATE_ADVICE','Additional airbricks or alternative ventilation measures should be installed at the earliest opportunity to reduce the risk of timber decay, fungal attack, and dampness to the sub-floor timbers.'),
 ('val_sub_floor_vents','ASSESSED','Sub-floor ventilation has been assessed as {ASSESSED}.'),
 # garage + outbuildings (legacy answers)
 ('val_garage','LEGACY_BLOCK','The property includes a block of garages, which was inspected as part of this survey.'),
 ('val_garage','LEGACY_GARAGE','The property includes {COUNT} {TYPE} garage, which was inspected as part of this survey.'),
 ('val_outbuildings','LEGACY_OUTBUILDINGS','The property includes outbuildings comprising {DESC}.'),
 ('val_outbuildings','LEGACY_OUTBUILDINGS_INSPECTED','The outbuildings were inspected as part of this survey where accessible.'),
 # site
 ('val_site','BOUNDARIES','The site boundaries are defined by {LIST}.'),
 ('val_site','BOUNDARIES_INSPECTED','The boundaries were inspected from within the site and from adjacent public areas where accessible.'),
 ('val_site','WELL_DEFINED','The boundaries appear well defined and clearly identifiable on the ground.'),
 ('val_site','WELL_DEFINED_LEGAL','Your legal adviser should confirm the precise extent of the boundaries from the title deeds.'),
 ('val_site','TREES','Trees were noted within root influencing distance of the property.'),
 ('val_site','TREES_TPO','Your legal adviser should confirm whether any Tree Preservation Orders are in place.'),
 ('val_site','TREES_ADVICE',"The proximity of the trees may influence the property's foundations and drainage, and specialist arboricultural advice should be obtained if any works to the trees are proposed."),
 # drainage
 ('val_drainage','SERVED','The property is served by {LIST}.'),
 ('val_drainage','SERVED_NOT_TESTED','The drainage system was not tested as part of this inspection.'),
 ('val_drainage','TEST_REQUIRED','A full drainage survey, including a CCTV inspection of the underground pipework, is recommended to confirm the condition, adequacy, and functionality of the system.'),
 ('val_drainage','TEST_REQUIRED_LEGAL','Your legal adviser should confirm any shared drainage responsibilities and associated maintenance obligations.'),
 # roof space
 ('val_roof_space','NO_ACCESS','Access to the roof space was not possible at the time of inspection.'),
 ('val_roof_space','NO_ACCESS_ASSESS','Accordingly, the condition of the roof timbers, insulation, water tanks, and any associated pipework could not be assessed.'),
 ('val_roof_space','NO_ACCESS_LIMITATION','This should be considered a limitation of this inspection.'),
 ('val_roof_space','LEGACY_ENTERED','The roof space was entered and inspected where accessible.'),
 ('val_roof_space','LEGACY_STRUCTURE','The roof structure is of {LIST} construction, which is consistent with the original building specification for a property of this age and type.'),
 ('val_roof_space','LIMITED','The inspection of the roof space was limited by {LIST}, which prevented a full examination of all areas.'),
 ('val_roof_space','LIMITED_CONCEALED','Concealed defects may exist in those areas that could not be inspected.'),
 # chimney breasts
 ('val_chimney_breasts','ARE','The chimney breasts within the property are {LIST}.'),
 ('val_chimney_breasts','NO_VENTS_RISK','Where chimney breasts have been sealed without adequate ventilation, there is a significant risk of condensation and dampness accumulating within the redundant flue.'),
 ('val_chimney_breasts','NO_VENTS_GRILLES','Appropriate ventilation grilles should be installed to each sealed fireplace opening to ensure adequate air circulation.'),
 ('val_chimney_breasts','REMOVED','Where chimney breasts have been removed at lower levels, your legal adviser should confirm that Building Regulations approval was obtained for the works and that adequate structural support has been provided to the remaining chimney stack and breast above.'),
 # external joinery (legacy ticks)
 ('val_external_joinery','LEGACY_FRAME_GLAZING','The windows and external joinery are of {FRAMES} frame construction, {GLAZING}.'),
 ('val_external_joinery','LEGACY_FRAME','The windows and external joinery are of {FRAMES} frame construction.'),
 ('val_external_joinery','LEGACY_GLAZING','The windows and external joinery are of {GLAZING}.'),
 ('val_external_joinery','LEGACY_INSPECTED','The windows were inspected from both the interior and exterior of the property where accessible.'),
]
add([('VB.%s.%s' % (s, k), s, t) for s, k, t in R])
print(len(R))
