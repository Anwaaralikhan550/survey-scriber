import sys
sys.path.insert(0, 'E:/survey-scriber/tool/valuation_bank')
from bankkeys import add

S = '{SUBJECT}'
NO_REPAIR = 'No immediate repair work is considered necessary at this stage.'
MAINT_GOOD = 'Ongoing routine maintenance should be undertaken to preserve the current condition and prevent deterioration.'
MAINT_NORMAL = 'Ongoing routine maintenance should be carried out in the normal way to preserve the current condition.'

rows = [
    ('GOOD_1', S + ' {IS_ARE} considered good, commensurate with the age and type of construction.'),
    ('GOOD_2', NO_REPAIR),
    ('GOOD_3', MAINT_GOOD),
    ('SATISFACTORY_1', S + ' {IS_ARE} considered satisfactory, commensurate with the age and type of construction.'),
    ('SATISFACTORY_2', NO_REPAIR),
    ('SATISFACTORY_3', MAINT_GOOD),
    ('REASONABLE_1', S + ' {IS_ARE} considered reasonable for a property of this age and type of construction.'),
    ('REASONABLE_2', NO_REPAIR),
    ('REASONABLE_3', MAINT_NORMAL),
    ('POOR_1', S + ' {IS_ARE} considered unsatisfactory and remedial work is necessary.'),
    ('POOR_2', 'It is recommended that a suitably qualified specialist be instructed to carry out a detailed investigation '
               'and to advise on the scope and cost of the necessary remedial works.'),
    ('FAIR_1', S + ' {HAS_HAVE} been assessed as fair.'),
    ('VERY_POOR_1', S + ' {HAS_HAVE} been assessed as very poor.'),
    ('RATING1_1', S + ' has been assessed as Condition Rating 1.'),
    ('RATING1_2', NO_REPAIR),
    ('RATING1_3', MAINT_GOOD),
    ('RATING2_1', S + ' has been assessed as Condition Rating 2.'),
    ('RATING2_2', 'Defects requiring repair or replacement have been identified, but these are not considered to be serious '
                  'or urgent at the present time.'),
    ('RATING2_3', 'Budget provision should be made for the recommended works.'),
    ('RATING3_1', S + ' has been assessed as Condition Rating 3.'),
    ('RATING3_2', 'Serious defects have been identified that require urgent attention and may pose a risk to the safety or '
                  'structural integrity of the property.'),
    ('RATING3_3', 'Immediate further investigation by a suitably qualified specialist is strongly recommended.'),
    ('OTHER_1', S + ' {HAS_HAVE} been assessed as {RATING}.'),
]
add([('VB.condition.' + sub, 'condition', text) for sub, text in rows])
