// Client edits 2 Nov 2026: his corrected text, word for word.
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/report_export/data/services/client_paragraph_rules.dart';

void main() {
  const chimney = 'group_e1_chimney_5';

  group('Chimney', () {
    test('Description is one paragraph without inner titles: number and place first, then built of and pots as one sentence (client, 11 Dec 2026)', () {
      expect(
        applyClientParagraphRules(chimney, [
          'Description: The chimney stack(s) are constructed of brick. The chimney stack(s) appear '
              'original. Pots: The chimney stack(s) are fitted with clay pots and metal flues. '
              'Number: The property has two stacks(s).',
          'Location: The chimney stack(s) are located to the rear and centre.',
        ]),
        [
          'Description: The property has two stack(s), and the chimney stack(s) are located to the rear and centre. '
              'The chimney stack(s) are constructed of brick and are fitted with clay pots and metal flues. '
              'The chimney stack(s) appear original.',
        ],
      );
    });

    test('the client sample of 11 Dec 2026', () {
      expect(
        applyClientParagraphRules(chimney, [
          'Description: The chimney stack(s) are built of brick.',
          'Pots: The chimney stack is fitted with clay pots.',
          'Number: The property has one stack(s).',
          'Location: The chimney stack(s) are located at side of the building.',
        ]),
        [
          'Description: The property has one stack(s), and the chimney stack(s) are located at side of the building. '
              'The chimney stack(s) are built of brick and is fitted with clay pots.',
        ],
      );
    });

    test('Description with only some of its parts', () {
      expect(
        applyClientParagraphRules(chimney, ['Description: The chimney stack(s) are built of brick.']),
        ['Description: The chimney stack(s) are built of brick.'],
      );
      expect(
        applyClientParagraphRules(chimney, ['Pots: The chimney stack(s) are fitted with clay pots.', 'Number: The property has one stack(s).']),
        ['The property has one stack(s). The chimney stack(s) are fitted with clay pots.'],
      );
      expect(
        applyClientParagraphRules(chimney, ['Number: The property has one stack(s).']),
        ['The property has one stack(s).'],
      );
    });

    test('Waterproofing: each item its own paragraph, "Condition:" title removed', () {
      expect(
        applyClientParagraphRules(chimney, [
          'Flashings: The waterproofing between the chimney stack and the roof covering (called the '
              'flashing) appears to be formed in lead. Condition: Where visible, the flashings appear '
              'in good condition. Defective flashings may allow water penetration and should be '
              'repaired by an appropriately qualified roofing contractor. Flaunching: The cement '
              'bedding around the base of the chimney pot (called flaunching) appears to be formed in '
              'mortar. Condition: Where visible, the flaunching appears in good condition. Defective '
              'flaunching may permit water penetration and reduce the stability of chimney pots. '
              'Repairs should be undertaken as part of routine maintenance or sooner where '
              'deterioration is significant. Pointing Condition: The mortar joints to the chimney '
              'stack appear in reasonable condition(s). Weathered or eroded pointing should be renewed '
              'to reduce further deterioration and water penetration. Damaged chimney pots: The '
              'chimney pots appear secure and weathered. Damaged or insecure chimney pots should be '
              'repaired or replaced to maintain weather resistance and safety.',
        ]),
        [
          'Flashings: The waterproofing between the chimney stack and the roof covering (called the '
              'flashing) appears to be formed in lead. Where visible, the flashings appear in good '
              'condition. Defective flashings may allow water penetration and should be repaired by '
              'an appropriately qualified roofing contractor.',
          'Flaunching: The cement bedding around the base of the chimney pot (called flaunching) '
              'appears to be formed in mortar. Where visible, the flaunching appears in good '
              'condition. Defective flaunching may permit water penetration and reduce the stability '
              'of chimney pots. Repairs should be undertaken as part of routine maintenance or sooner '
              'where deterioration is significant.',
          'Pointing Condition: The mortar joints to the chimney stack appear in reasonable '
              'condition(s). Weathered or eroded pointing should be renewed to reduce further '
              'deterioration and water penetration.',
          'Damaged chimney pots: The chimney pots appear secure and weathered. Damaged or insecure '
              'chimney pots should be repaired or replaced to maintain weather resistance and safety.',
        ],
      );
    });

    test('Aerials and Chimney Defects are separate; "including:" is not a title', () {
      expect(
        applyClientParagraphRules(chimney, [
          'Aerials and satellite dishes: An aerial is attached to the chimney stack. Where secure, no '
              'action is currently required. Chimney Defects: One or more chimney defects were '
              'observed, including: missing flashings and spalled bricks. Repairs should be undertaken.',
        ]),
        [
          'Aerials and satellite dishes: An aerial is attached to the chimney stack. Where secure, no '
              'action is currently required.',
          'Chimney Defects: One or more chimney defects were observed, including: missing flashings '
              'and spalled bricks. Repairs should be undertaken.',
        ],
      );
    });

    test('the general chimney Condition keeps its title', () {
      const condition = 'Condition: Where visible, the chimney stack(s) appear in good condition.';
      expect(applyClientParagraphRules(chimney, [condition]), [condition]);
    });
  });

  test('Main Walls: the paragraph breaks he marked in red', () {
    expect(
      applyClientParagraphRules('group_e4_main_walls_15', [
        'Description: The external walls of the main building are constructed of 250 mm solid brick. '
            'Condition: Where visible, the walls appear in reasonable condition, consistent with their '
            'age and type of construction. No repair required: No significant defects requiring '
            'immediate attention were identified unless otherwise stated below. Routine maintenance '
            'should be expected. Painted Walls: The external wall surfaces, or parts of them, have '
            'been painted.',
      ]),
      [
        'Description: The external walls of the main building are constructed of 250 mm solid brick.',
        'Condition: Where visible, the walls appear in reasonable condition, consistent with their '
            'age and type of construction.',
        'No repair required: No significant defects requiring immediate attention were identified '
            'unless otherwise stated below. Routine maintenance should be expected.',
        'Painted Walls: The external wall surfaces, or parts of them, have been painted.',
      ],
    );
  });

  test('Rain Water Goods, Conservatory and Other Joinery split the same way', () {
    expect(
      applyClientParagraphRules('group_e3_rain_water_goods_13',
          ['Condition: Where visible, fine. No repair required: None needed.']),
      ['Condition: Where visible, fine.', 'No repair required: None needed.'],
    );
    expect(
      applyClientParagraphRules('group_e7_conservatory_and_porches_26',
          ['Condition: Doors fine. No defects noted: None.']),
      ['Condition: Doors fine.', 'No defects noted: None.'],
    );
    expect(
      applyClientParagraphRules('group_e8_other_joinery_and_finishes_31',
          ['Inspected: Could not inspect. Inspected: From ground level.']),
      ['Inspected: Could not inspect.', 'Inspected: From ground level.'],
    );
  });

  test('condition rating stands alone so it can print bold', () {
    expect(
      applyClientParagraphRules('group_e4_main_walls_15', [
        'Some walls. Condition rating is: 1. The element(s) are performing their intended function.',
      ]),
      [
        'Some walls.',
        'Condition rating is: 1.',
        'The element(s) are performing their intended function.',
      ],
    );
  });

  test('elements he did not name are left alone', () {
    const doors = 'Condition: Doors fine. No defects noted: None.';
    expect(applyClientParagraphRules('group_e6_outside_doors_23', [doors]), [doors]);
    expect(applyClientParagraphRules('group_e2_roof_covering_9', [doors]), [doors]);
  });

  group('Cellar', () {
    const inside = 'group_f9_other_81';

    test('his heading, his labels and his order', () {
      expect(
        applyClientParagraphRules(inside, [
          'Condition rating is: 2.',
          'General Maintenance: Ancillary internal areas should be inspected periodically.',
          'Description: Internal communal parts to the property comprise a hallway.',
          'Cellar/Basement Not inspected: The property has a cellar or basement, but it could not be inspected.',
          'Walls: The property incorporates a cellar, basement and the walls are formed in bricks materials.',
          'Floor: The floor is constructed of stone.',
          'Condition: Where visible, the cellar appears in good condition. Minor dampness may be expected. '
              'No defects noted: No significant defects requiring immediate attention were identified unless '
              'otherwise stated below. Routine maintenance is recommended.',
          'In use: The cellar or basement has been adapted for use as storage or other uses.',
          'Timber decay: Decay was noted in exposed floor joists within the cellar.',
          'Repair: The landing areas are worn.',
        ]),
        [
          'Condition rating is: 2.',
          'Description: Internal communal parts to the property comprise a hallway.',
          '[[SUBHEADING]] Cellar',
          'Not inspected: The property has a cellar or basement, but it could not be inspected.',
          'Walls: The property incorporates a cellar, basement and the walls are formed in bricks materials.',
          'Floor: The floor is constructed of stone.',
          'Condition: Where visible, the cellar appears in good condition. Minor dampness may be expected.',
          'No defects noted: No significant defects requiring immediate attention were identified unless '
              'otherwise stated below. Routine maintenance is recommended.',
          'In use: The cellar or basement has been adapted for use as storage or other uses.',
          'Timber decay: Decay was noted in exposed floor joists within the cellar.',
          'General Maintenance: Ancillary internal areas should be inspected periodically.',
          'Repair: The landing areas are worn.',
        ],
      );
    });

    test('no cellar answers: nothing is added or moved', () {
      const phrases = [
        'General Maintenance: Ancillary internal areas should be inspected periodically.',
        'Description: Internal communal parts to the property comprise a hallway.',
      ];
      expect(applyClientParagraphRules(inside, phrases), phrases);
    });
  });

  group('Construction (client, 11 Dec 2026): one continuous paragraph without the titles', () {
    const construction = 'group_construction_2';
    test('the seven lines become one paragraph, the walls in one sentence', () {
      expect(
        applyClientParagraphRules(construction, [
          'Type: The property is believed to be built using cavity wall construction.',
          'Roof type: The main pitched roof over the building is built of prefabricated trussed rafters.',
          'Roof cover: The roof is covered with concrete tiles.',
          'External walls: The external walls are constructed of cavity brick walls.',
          'Internal walls: Internal walls are constructed of solid masonry and timber stud partitions.',
          'Floors: The floors are of solid concrete and suspended timber construction.',
          'Windows: The windows are fitted with PVCu frames incorporating double glazed units.',
        ]),
        [
          'The property is believed to be built using cavity wall construction. The main pitched roof over the building is built of '
              'prefabricated trussed rafters. The roof is covered with concrete tiles. The external walls are constructed of cavity brick walls, '
              'and the internal walls are constructed of solid masonry and timber stud partitions. The floors are of solid concrete and '
              'suspended timber construction. The windows are fitted with PVCu frames incorporating double glazed units.',
        ],
      );
    });

    test('only some lines: the same paragraph without the missing ones; the other paragraphs stay after it', () {
      expect(
        applyClientParagraphRules(construction, [
          'Type: The property is believed to be built using cavity wall construction.',
          'Internal walls: Internal walls are constructed of solid masonry.',
          'Construction has been identified from visible inspection only and has not been confirmed by opening concealed elements.',
        ]),
        [
          'The property is believed to be built using cavity wall construction. Internal walls are constructed of solid masonry.',
          'Construction has been identified from visible inspection only and has not been confirmed by opening concealed elements.',
        ],
      );
    });

    test('nothing of Construction answered: nothing is added', () {
      expect(applyClientParagraphRules(construction, const []), isEmpty);
      expect(applyClientParagraphRules(construction, ['Something else.']), ['Something else.']);
    });
  });
}
