"""The client's Valuation sentences (file "Inspection for Valuation", 29 Nov 2026), one per Inspection rule.

Key = Inspection rule id; value = the client's sentence with each slash list replaced by the rule's own {TOKEN}.
Rules of the imported screens that are not here print nothing in the Valuation report (empty bank text = switched off,
the portal can switch them on). COPY_INSPECTION lists rules whose Inspection sentence is kept: the client's list names
the option but gives no separate wording.
"""

OLD_ROOF = ('Old roof covering: The roof covering over the building is old and may have reached, or be nearing, the end of '
            'its useful life and will need to be stripped and renewed soon. If re-covered in heavier materials the timbers '
            'may need to be strengthened to comply with current Building Regulations. Further, although functioning '
            'satisfactorily, older roof coverings should be expected to require increased maintenance and eventual '
            'replacement as part of their normal service life.')

S = {
    # Outside
    'e0_ground': 'My inspection of the exterior was carried out from ground level and other reasonably accessible positions.',
    'e0_vantage': ('My inspection was restricted by the surrounding elements, including the layout of the area, and available '
                   'vantage points from which I was able to view the property.'),
    'e1_stack_construction': 'Description: The chimney stack(s) are constructed of {CS_STACK_CONSTRUCTION}.',
    'e1_stack_appearance': 'Some or all the stacks are {CS_STACK_APPEARANCE}.',
    # Client 7 Dec 2026: the Inspection sentence for the pots (its master is the chimney, so it is written here)
    'e1_stack_pots': 'Pots: The chimney stack(s) are fitted with {CS_STACK_POT_TYPES}.',
    # Client 15 Dec 2026: "Add removed chimney or pots" (first sentence of the Inspection wording; the legal adviser sentence is not in her text)
    'e1l_removed': 'Removed chimney or pots: The chimney stack(s) or pots to the {CS_REMOVED_LOCATIONS} have been {CS_REMOVED_WHAT}.',
    'e1l_condition': ('Condition: Where visible, the chimney stack(s) appear in {CS_STACK_CONDITION} condition, consistent with '
                      'their age and construction.'),
    'e2_desc_pitched': 'Description: The {RC_TYPE} roof covering to the {RC_LOCATION} is covered with {RC_MATERIAL}.',
    'e2_desc_mansard': 'Description: The {RC_TYPE} roof covering to the {RC_LOCATION} is covered with {RC_MATERIAL}.',
    'e2_cond_pitched': ('Condition: Where visible, the roof covering appears in {RC_TYPE_CONDITION} condition, consistent with '
                        'its age and construction.'),
    'e2_cond_mansard': ('Condition: Where visible, the roof covering appears in {RC_TYPE_CONDITION} condition, consistent with '
                        'its age and construction.'),
    'e2_old_pitched': OLD_ROOF,
    'e2_old_mansard': OLD_ROOF,
    # Roof type "Other" (client, 3 Dec 2026): the same sentences, its typed words complete {RC_TYPE}
    'e2_desc_other': 'Description: The {RC_TYPE} roof covering to the {RC_LOCATION} is covered with {RC_MATERIAL}.',
    'e2_cond_other': ('Condition: Where visible, the roof covering appears in {RC_TYPE_CONDITION} condition, consistent with '
                      'its age and construction.'),
    'e2_old_other': OLD_ROOF,
    'e2_flat_desc': 'Flat roof coverings: The flat roof covering over the building is formed in {RC_MATERIAL}.',
    'e2_flat_cond': ('Condition: Where visible, the roof appears in {RC_TYPE_CONDITION} condition, consistent with its age '
                     'and construction.'),
    'e2_flat_old': OLD_ROOF,
    'e3_desc': 'Description: The rainwater goods comprise {RWG_TYPE} gutters, downpipes, and associated fittings.',
    'e3_cond': ('Condition: Where visible, the rainwater goods appear in {RWG_CONDITION} condition, consistent with their age '
                'and construction.'),
    'e4_desc_solid': 'Description: The external walls of the building are constructed of {WALL_THICKNESS} {WALL_TYPE} walls.',
    'e4_desc_cbrick': 'Description: The external walls of the building are constructed of {WALL_THICKNESS} {WALL_TYPE} walls.',
    'e4_desc_cblock': 'Description: The external walls of the building are constructed of {WALL_THICKNESS} {WALL_TYPE} walls.',
    'e4_desc_stud': 'Description: The external walls of the building are constructed of {WALL_THICKNESS} {WALL_TYPE} walls.',
    'e4_desc_other': 'Description: The external walls of the building are constructed of {WALL_THICKNESS} {WALL_TYPE} walls.',
    'e4_cond_solid': ('Condition: Where visible, the walls appear in {WALL_CONDITION_VALUE} condition, consistent with their age '
                      'and construction.'),
    'e4_cond_cbrick': ('Condition: Where visible, the walls appear in {WALL_CONDITION_VALUE} condition, consistent with their age '
                       'and construction.'),
    'e4_cond_cblock': ('Condition: Where visible, the walls appear in {WALL_CONDITION_VALUE} condition, consistent with their age '
                       'and construction.'),
    'e4_cond_stud': ('Condition: Where visible, the walls appear in {WALL_CONDITION_VALUE} condition, consistent with their age '
                     'and construction.'),
    'e4_cond_other': ('Condition: Where visible, the walls appear in {WALL_CONDITION_VALUE} condition, consistent with their age '
                      'and construction.'),
    'e5_desc': 'Description: The windows are formed of {WIN_TYPES} framed units.',
    'e5_glazing': 'Glazing: The glazing comprises {WIN_GLAZING}.',
    'e5_condition': ('Condition: Where visible, the windows appear in {WIN_CONDITION} condition, consistent with their age and '
                     'construction.'),
    'e4_cladding': 'Cladding: The external wall finish or cladding comprises {WALL_CLADDING}.',
    'e4_ews1_req': ('EWS1 form required: The external wall construction observed during my inspection indicates that a '
                    'detailed assessment of the external wall system may be required to confirm compliance with current fire '
                    'safety requirements. Where required, confirmation of the fire performance of the external wall system can '
                    'only be provided by a suitably qualified fire safety professional following a detailed assessment and, '
                    'where applicable, the issue of a valid EWS1 form.'),
    'e4_moisture': ('Moisture meter readings: Random moisture readings were taken to accessible internal wall surfaces using a '
                    'hand-held electronic moisture meter.'),
    'e4_damp': ('Damp found: Elevated moisture readings were recorded to sections of the internal wall surfaces that include '
                '{DAMP_LOCATIONS}.'),
    'e4_pen': ('Penetrating damp cause: This may have been affected by penetrating damp probably caused by {DAMP_CAUSES}. When '
               'the problem has been resolved, the wall may need to be repaired.'),
    'e4_mv_2': ('No Structural Movement: Although I did not observe any evidence of significant structural movement during my '
                'inspection, I cannot be categorical that none has occurred, as all buildings are subject to some degree of '
                'movement, such as normal settlement and seasonal thermal or moisture-related movement. It is also possible '
                'that evidence of movement, including cracks, may be concealed by floor coverings, decorations, fitted '
                'furniture, or other obstructions.'),
    'e4_mv_3': ('Normal defects: I noted no evidence of any significant recent or progressive structural movement within the '
                'property. However, there are signs that the property has experienced some historic movement, as evidenced by '
                'cracking to external and internal wall surfaces, at junctions and around openings.'),
    'e4_mv_recent': ('Recent defects: Movement and settlement cracks were noted to some of the walls of the building '
                     'potentially arising from settlement, seasonal soil moisture changes, nearby vegetation, point loading, '
                     'etc. and this is considered structurally significant.'),
    'e4_mv_recurring': ('Recurring defects: Some of the outside wall(s) of the building have been repaired, indicating that the '
                        'building has been affected by previous movement. However, recent cracking suggests that movement may '
                        'have recurred.'),
    'e4_mv_thermal': ('Differential Thermal Movement: Some of the observed cracking is consistent with differential thermal '
                      'settlement or movement between the replacement windows and doors and the surrounding wall construction.'),
    'e4_mv_rods': ('Restraint steel rods: Lateral restraint steel rods have been installed to address previous structural '
                   'movement. Based on my visual inspection, the installation appears longstanding, and I noted no evidence '
                   'of recent or progressive movement associated with the areas inspected.'),
    'e4_mv_0': ('Minor subsidence: Diagonally stepped and other similar cracks were noted to the external elevations of the '
                'property. Evidence of previous repairs, including localised repointing and repairs to the bay and other wall '
                'sections, was also observed.'),
    'e4_mv_1': ('Significant subsidence: Significant diagonally stepped and other similar cracks associated with structural '
                'movement were noted to the building, the corresponding internal walls, and the party walls.'),
    'e4_tree_defects': ('Tree defects noted: There are trees located close to the property, and I noted defects that may be '
                        'associated with their influence, including {TREE_DEFECTS}.'),
    # Inside
    'f0_limited': 'The inspection of the internal accommodation was limited by {F0_LIMITS}.',
    'f1_loft': ('Loft converted: The original roof structure has been substantially altered to form the loft conversion, with '
                'most structural elements now concealed from view. Consequently, I am unable to comment on the condition of '
                'the concealed areas. Your legal advisers must verify that all necessary planning permissions, Building '
                'Regulations approvals, and required interim and final inspections were obtained for the conversion before '
                'you commit to the purchase.'),
    'f1_desc': 'Description: The roof structure is formed in {RS_CONSTRUCTION} construction.',
    'f1_cond': ('Condition: Where visible, the roof structure appears in {RS_CONDITION} condition, consistent with its age and '
                'construction.'),
    'f1_spray': ('Spray foam insulation: Spray foam insulation has been applied to the underside of the roof, fully or partially '
                 'concealing the roof structure and preventing a full inspection of the roof covering and timbers. This may '
                 "adversely affect the property's mortgageability, insurability and future saleability, as many lenders and "
                 'insurers require specialist reports or removal of the insulation before accepting the property.'),
    'f1_wb_yes': ('Wood Boring Noted: Evidence of {WB_ACTIVITY} wood-boring insect activity was observed. Further inspection by '
                  'an appropriately qualified timber specialist is recommended where activity appears active or widespread. '
                  'Otherwise, for historic activity, further enquiries should be made to the vendor regarding its history, '
                  'treatment work, and guarantee certificates.'),
    'f1_rot': ('Timber Decay: Evidence of {TIMBER_DECAY} timber decay was observed. The source of moisture should be identified '
               'and promptly rectified before repairs are undertaken. Ventilation to the roof space should be maintained to '
               'prevent conditions favourable to rot.'),
    'f2_desc': ('Description: The ceilings are formed in {CEILING_MATERIALS} ceilings. The ceiling finishes comprise '
                '{CEILING_FINISHES} finishes.'),
    'f2_cond': ('Condition: Where visible, the ceilings appear in {CEILING_CONDITION} condition, consistent with their age and '
                'construction.'),
    'f3_desc': 'Description: The walls are formed of {WALL_CONSTRUCTION} construction.',
    'f3_cond': ('Condition: Where visible, the walls and partitions appear in {WALL_CONDITION} condition, consistent with their '
                'age and construction.'),
    # Client 7 Dec 2026: Floor Covering covers the finishes only (the Inspection wording after "formed in ... construction.")
    'f4_desc': 'Description: The floor finishes comprise {FLOOR_FINISHES} finishes.',
    'f4_cond': ('Condition: Where visible, the floors appear in {FLOOR_CONDITION} condition, consistent with their age and '
                'construction.'),
    'f6_worktops': 'Worktop(s): The {WT_ROOMS} worktops are built from {WORKTOP_MATERIALS} material.',
    'f6_fittings': 'Fittings: The {FT_ROOMS} wall and base units are built from {FITTING_MATERIALS} material.',
    'f6_cond': 'Condition: Where visible, they appear in {FITTING_CONDITION} condition.',
    # Services
    # Client 7 Dec 2026: the Inspection sentences "Metre not found", in the client's spelling of the Valuation form (Meter)
    'g1_meter_nf': ('Meter not found: I did not find the electric meter. Please ask the vendor about the location of the mains '
                    'electricity meter, as you must know where it is located.'),
    'g2_meter_nf': ('Meter not found: I did not find the gas meter. Please ask the vendor about the location of the gas meter, '
                    'as you must know where it is located.'),
    'g1_meter': ('Meter: There is a mains electricity supply connected to the property, and the meter unit is located '
                 '{ELE_METER_LOCATION}.'),
    'g1_cu': 'Consumer unit: There is a consumer unit(s) installed {ELE_CU_LOCATION}.',
    'g1_dated': ('Dated or Old: The installation appears to comprise dated or older electrical components and would require '
                 'upgrading to current standards.'),
    'g2_meter': ('Gas meter: There is a mains gas connection to the property, and the meter unit is located '
                 '{GAS_METER_LOCATION}.'),
    'g2_oil': ('Oil tank: The property is served by an oil-fired heating system with a {OIL_TANK_TYPE} storage tank located at '
               'the {OIL_TANK_LOCATION}.'),
    'g3_stopcock': ('Stopcock found: There is an independent mains water supply to the property. The stopcock within the '
                    'property is located {WATER_STOPCOCK_LOCATION}.'),
    'g5_boiler': ('Water heating: The hot water is provided by the {HEAT_WATER_BOILER_TYPE} that is installed in the '
                  '{HEAT_WATER_BOILER_LOCATION}.'),
    'g6_public': 'Septic Tank: The property is connected to a public sewer.',
    'g6_septic': 'Septic Tank: The property is connected to a septic tank.',
    'g6_cesspit': 'Septic Tank: The property is connected to a cesspit.',
}

# The client lists these as options of the same sentence but gives no separate wording: keep the Inspection sentence.
# The client's General Details sentences (same file): the Valuation General Details screen keeps its own fields and keys;
# only the wording changes. '' switches a sentence off (the client's file has no such sentence).
GENERAL_DETAILS = {
    'VB.general_details.PARTY_NONE': 'I am not aware of any conflict of interest in this instruction as defined by the current RICS Valuations Professional Standards incorporating the RICS Valuation - Global Professional Standards and the RICS Rules of Conduct. Should any conflict become apparent before completion of the inspection or report, you will be informed immediately.',
    'VB.general_details.PARTY_CONFLICT': 'I suspect that a conflict-of-interest issue may exist in this transaction as defined by current RICS Valuation Standards and the RICS Rules of Conduct. I am known to one or more persons connected to the property owner or to an interest in the property.',
    'VB.general_details.WEATHER': 'Weather: At the time of my inspection, the weather was {WEATHER}.',
    'VB.general_details.WEATHER_NOTE': '',
    'VB.general_details.PROPERTY_TYPE': 'Property type: The property is {ARTICLE} {TYPE}.',
    'VB.general_details.PROPERTY_TYPE_BEDROOM': 'Property type: The property is {ARTICLE} {TYPE} with {BEDROOMS} bedroom.',
    'VB.general_details.PROPERTY_TYPE_BEDROOMS': 'Property type: The property is {ARTICLE} {TYPE} with {BEDROOMS} bedrooms.',
    'VB.general_details.YEAR_BUILT': 'Year built: The property is understood to have been built in {YEAR}.',
    'VB.general_details.YEAR_UNKNOWN': 'Year built: The exact construction date is unknown.',
    'VB.general_details.YEAR_TAIL': '',
    'VB.general_details.CONSTRUCTION': 'Type: The property is believed to be built using {LIST} construction.',
    'VB.general_details.EXTENDED': 'Extended: The property has been extended to provide {LIST} accommodation.',
    'VB.general_details.EXTENDED_WHEN': 'Extended: The property has been extended in {YEAR} to provide {LIST} accommodation.',
    'VB.general_details.EXTENDED_YEAR': 'Extended: The property has been extended in {YEAR}.',
    'VB.general_details.STATUS': 'Status: At the time of my inspection, the property was {STATUS}.',
    'VB.general_details.FINISHES': 'At the time of the inspection, the property is {FINISHES}, and the floors are {CARPETED}.',
    'VB.general_details.FINISHES_ONLY': 'At the time of the inspection, the property is {FINISHES}.',
    'VB.general_details.FLOORS_ONLY': 'At the time of the inspection, the floors are {CARPETED}.',
    'VB.general_details.TENURE': 'The property is held on a {TENURE} basis.',
    'VB.general_details.TENURE_ADVICE': '',
    'VB.general_details.PURPOSE': ('The inspection has been carried out for the purpose of calculating the {REASON} value of the '
                                   'subject property.'),
    'VB.general_details.LISTED_BUILDING': ('Listed building: The property is understood to be a listed building. Where the '
                                           'property is listed, your legal adviser should advise you regarding the implications '
                                           'for future alterations, repairs, and maintenance.'),
    'VB.general_details.CONCRETE_ADVISORY': ('Concrete/Precast Concrete Walls: Where the property is of concrete or precast '
                                              'concrete panel construction, some lenders may regard this as non-standard forms of '
                                              'construction. Consequently, the availability of mortgage finance may be more '
                                              'limited than for traditionally constructed properties. Further enquiries to your '
                                              'lender or broker are recommended.'),
    # Heating: the client's Boiler sentence has one list (boiler types, heat pumps, forced air) and one location list
    # Client 7 Dec 2026: one sentence for all the boiler types, no place ("remove all location")
    'VB.activity_services_heating_about_heating.BOILER_CLIENT': 'Boiler: The property is heated by {TYPE}.',
    # Client 7 Dec 2026: "incorrect sentence for damp not found, see phrase from inspection" (Inspection: Walls and Partitions, No Damp)
    'VB.val_damp_meter.NO_DAMP_FOUND': ('No Damp: Random moisture readings were taken to accessible wall surfaces using a hand-held electronic '
                                        'moisture meter. No elevated moisture readings were recorded at the time of inspection.'),
    # Valuation and Completions: labels and order as in the client's samples (1 Dec 2026)
    # client answer 6 (5 Dec 2026): her sentence, no "Valuation:" label
    'VB.valuation.PURCHASE_PRICE': ("The valuation of {AMOUNT} represents my professional opinion of the property's Market Value as "
                                    'at the valuation date and is supported by the comparable evidence considered.'),
    'VB.valuation.REINSTATEMENT_COST': 'Reinstatement cost: {AMOUNT}.',
    'VB.valuation.HIGHER_REINSTATEMENT': ('Higher Reinstatement cost: The reinstatement cost exceeds the purchase price; this is '
                                          'not unusual and does not indicate an error.'),
    # Ground / Other Structures
    'VB.accommodation_summary.PARKING': 'Parking: The property comes with {LIST}.',
    'VB.accommodation_summary.GARAGE': 'Garage: The property comes with {LIST}.',
    'VB.accommodation_summary.OUTBUILDING': 'Outbuilding: The external structures on the grounds include {LIST}.',
    'VB.accommodation_summary.GARDEN': 'The property benefits from garden areas.',
    'VB.accommodation_summary.GARDEN_AREAS': 'The property benefits from garden areas to the {LIST} of the property.',
    # Condition: the restrictions box becomes a notes box
    'VB.overall_condition.RESTRICTIONS': 'Notes on the overall condition: {RESTRICTIONS}',
    # Valuation and Completions: only the valuation sentence, the reinstatement sentences and the higher-reinstatement one
    'VB.valuation.ESTIMATED_VALUE': '',
    'VB.valuation.OPEN_MARKET_VALUE': '',
    'VB.valuation.OPEN_MARKET_VALUE_PURPOSE': '',
    'VB.valuation.SHARE_VALUE': '',
    'VB.valuation.SHARE_PERCENT': '',
    'VB.valuation.AFTER_WORKS': '',
    'VB.valuation.RETENTION': '',
    'VB.valuation.RETENTION_RELEASE': '',
    'VB.valuation.SUITABLE_SECURITY': '',
}

COPY_INSPECTION = {
    'g5_immersion',
    # Client 7 Dec 2026 ("no sentence for ..., see phrase from inspection"): the sentence of the Inspection form, as it is.
    'e1l_number',
    'e4_finish_solid', 'e4_finish_cbrick', 'e4_finish_cblock', 'e4_finish_stud', 'e4_finish_other',
    'f0_concealed', 'f0_roofspace', 'f0_visual', 'f0_roofavail', 'f0_rnfi', 'f0_unsafe',
    'g1_cu_nf',
    'g2_smell', 'g2_capped', 'g2_dated',
    'g3_not_found', 'g3_lead',
    'g4_no_heating', 'g4_not_found', 'g4_communal', 'g4_room_heaters', 'g4_old_boiler',
    'g5_not_found', 'g5_communal', 'g5_poor_ins',
    'g6_chamber',
}

# Rules the Valuation report no longer asks for (the client's Boiler sentence replaced them). Their bank keys stay, retired,
# with the old text, so phones that still run the earlier engine keep printing them; this engine ignores them.
RETIRED_RULES = {'g4_boiler', 'g4_ashp', 'g4_gshp', 'g4_forced_air'}
