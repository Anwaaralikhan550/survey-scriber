import sys
sys.path.insert(0, 'E:/survey-scriber/tool/valuation_bank')
from bankkeys import add

R = [
 # damp meter (legacy answers)
 ('val_damp_meter','LEGACY_FOUND_METER','Moisture readings were taken with a calibrated electronic moisture meter at representative points to the internal faces of external walls.'),
 ('val_damp_meter','LEGACY_FOUND_ELEVATED','Elevated moisture levels were detected.'),
 ('val_damp_meter','LEGACY_FOUND_LOCATION','Elevated readings were noted at {LOCATION}.'),
 ('val_damp_meter','LEGACY_FOUND_SPECIALIST','Further investigation by a specialist damp surveyor is recommended to establish the cause, extent, and appropriate remedial treatment for the dampness identified.'),
 ('val_damp_meter','LEGACY_NO_DAMP_METER','Moisture readings were taken with a calibrated electronic moisture meter at representative points to the internal faces of external walls at both ground and upper floor levels where accessible.'),
 ('val_damp_meter','LEGACY_NO_DAMP_RESULT','At the time of my inspection, the readings obtained were within acceptable parameters, and no visible signs of dampness, staining, or efflorescence were observed.'),
 ('val_damp_meter','LEGACY_OTHER','Damp meter readings indicated: {READING}.'),
 # timber
 ('val_timber_defects','EVIDENCE','Evidence of {LIST} was noted during the inspection.'),
 ('val_timber_defects','SERIOUS','This is a potentially serious defect which, if left untreated, may spread and cause significant damage to the building fabric.'),
 ('val_timber_defects','SPECIALIST','A specialist timber and damp report is strongly recommended before exchange of contracts to establish the full extent of the defect, the risk of spread, and the cost of remedial treatment.'),
 # electric
 ('val_electric_material','WIRING','Where visible, the electrical wiring is {LIST}.'),
 ('val_electric_material','WIRING_LIMITED','Only a limited visual inspection of the electrical installation was possible, as the majority of the wiring is concealed within the building fabric.'),
 ('val_electric_material','AGE','The electrical installation appears {LIST}.'),
 ('val_electric_material','AGE_EICR','A current Electrical Installation Condition Report (EICR), carried out by a competent electrician registered with an appropriate Part P scheme, should be obtained to confirm the safety and adequacy of the installation.'),
 # gas
 ('val_gas','MAINS','The property is connected to mains gas supply.'),
 ('val_gas','MAINS_NOT_TESTED','The gas installation was not tested as part of this inspection.'),
 ('val_gas','MAINS_CERTIFICATE','A current Gas Safety Certificate, issued by a Gas Safe registered engineer, should be obtained to confirm the safety and adequacy of the installation.'),
 ('val_gas','NONE','The property does not have a gas supply connected at the present time.'),
 ('val_gas','OTHER','The gas supply is {SUPPLY}.'),
 ('val_gas','OTHER_CERTIFICATE','A current Gas Safety Certificate, issued by a Gas Safe registered engineer, should be obtained.'),
 # water
 ('val_water','MAINS','The property is connected to mains water supply.'),
 ('val_water','MAINS_NOT_TESTED','The water supply system was not tested as part of this inspection.'),
 ('val_water','PRIVATE','The property is served by a private water supply.'),
 ('val_water','PRIVATE_LEGAL','Your legal adviser should confirm the adequacy, quality, and any regulatory requirements associated with the private supply, including water testing and maintenance obligations.'),
 ('val_water','OTHER','The water supply is {SUPPLY}.'),
 ('val_water','OTHER_LEGAL','Your legal adviser should confirm the terms and adequacy of this supply.'),
 # hot water / central heating
 ('val_hot_water_central_heating','FUEL','The hot water and central heating system is fuelled by {LIST}.'),
 ('val_hot_water_central_heating','HEAT','Heat is distributed throughout the property by {LIST}.'),
 ('val_hot_water_central_heating','NO_HEATING','No central heating system is installed within the property at the present time.'),
 ('val_hot_water_central_heating','COVERAGE','The system provides {COVERAGE} central heating coverage to the accommodation.'),
 ('val_hot_water_central_heating','NOT_TESTED','The heating system was not tested as part of this inspection.'),
 ('val_hot_water_central_heating','SERVICE_RECORD','A current service record should be obtained to confirm the system has been regularly maintained.'),
 ('val_hot_water_central_heating','SERVICED_ANNUALLY',"The boiler and associated system should be serviced annually by a suitably qualified engineer in accordance with the manufacturer's instructions and current regulations."),
 # smoke detectors
 ('val_smoke_detectors','MAINS_NOTED','Mains-powered smoke detectors were noted to be installed within the property.'),
 ('val_smoke_detectors','MAINS_TESTING',"The detectors should be tested regularly in accordance with the manufacturer's guidelines and replaced in accordance with the recommended service life."),
 ('val_smoke_detectors','MAINS_CO','Carbon monoxide detectors should also be installed where gas or solid fuel appliances are present.'),
 ('val_smoke_detectors','NOT_CONFIRMED','I was unable to confirm the presence of mains-powered smoke detectors within the property.'),
 ('val_smoke_detectors','NOT_CONFIRMED_RECOMMEND','It is strongly recommended that appropriate smoke detectors are installed on every floor, along with carbon monoxide detectors where gas or solid fuel appliances are present, in accordance with current Building Regulations and fire safety guidance.'),
 # overall condition
 ('overall_condition','OVERALL_CONDITION','Having regard to the age, type, and style of the property, and based upon my thorough inspection, {CONDITION}'),
 ('overall_condition','RESTRICTIONS','The following restrictions or matters that may affect the value or use of the property should be noted: {RESTRICTIONS}'),
 # valuation
 ('valuation','PURCHASE_PRICE','Based on an analysis of recent comparable sales for similar properties in the locality, the agreed purchase price of {AMOUNT} appears reasonable in current market conditions.'),
 ('valuation','ESTIMATED_VALUE','The pre-inspection estimated value provided to us was {AMOUNT}.'),
 ('valuation','OPEN_MARKET_VALUE','In my opinion, the open market value of the property, subject to the assumptions, special assumptions, and conditions set out in this report, is considered to be adequate security for the proposed mortgage advance.'),
 ('valuation','OPEN_MARKET_VALUE_PURPOSE','The valuation opinion is provided for the stated purpose and remains subject to the assumptions, special assumptions, and limiting conditions in this report.'),
 ('valuation','SHARE_VALUE',"The value attributable to the applicant's share of the property is assessed at {AMOUNT}."),
 ('valuation','SHARE_PERCENT',"The applicant's share represents {PERCENT}% of the whole property."),
 ('valuation','AFTER_WORKS','The estimated market value of the property following satisfactory completion of the recommended essential repair works is {AMOUNT}.'),
 ('valuation','RETENTION','A retention of {AMOUNT} is recommended to cover the cost of the essential repair works identified in this report.'),
 ('valuation','RETENTION_RELEASE','The retention should not be released until satisfactory completion of the works has been confirmed.'),
 ('valuation','SUITABLE_SECURITY','In my opinion, the property provides suitable security for mortgage lending purposes, subject to the conditions and recommendations set out in this report.'),
 ('valuation','REINSTATEMENT_DEFINITION','The reinstatement cost of your home represents the estimated cost of completely rebuilding the property if it is destroyed, for example, by fire.'),
 ('valuation','REINSTATEMENT_DIFFERS','This figure differs from the market value of the property, as it relates solely to the cost of materials and labour required to reconstruct the building to its current form.'),
 ('valuation','REINSTATEMENT_ESTIMATE','The estimated reinstatement cost for this property is {AMOUNT}.'),
 ('valuation','HIGHER_REINSTATEMENT','The reinstatement cost exceeds the purchase price; this is not unusual and does not indicate an error.'),
 # floor plan
 ('scan_floor_plan','SCANNED','Floor plan scanned during the valuation inspection.'),
]
add([(f'VB.{s}.{sub}', s, t) for s, sub, t in R])
