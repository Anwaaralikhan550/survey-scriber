import 'reflect-metadata';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { UpdateBookingDto } from './booking.dto';

/** A booking can be edited to a home survey, a building survey (Level 3) or a valuation, and to nothing else. */
describe('UpdateBookingDto survey type', () => {
  const errorsFor = async (surveyType: unknown) =>
    (await validate(plainToInstance(UpdateBookingDto, { surveyType }))).filter(
      (e) => e.property === 'surveyType',
    );

  it.each(['home_survey', 'building_survey', 'valuation'])('accepts %s', async (surveyType) => {
    expect(await errorsFor(surveyType)).toHaveLength(0);
  });

  it.each(['level3', 'BUILDING_SURVEY', 'snagging', ''])('refuses %s', async (surveyType) => {
    expect(await errorsFor(surveyType)).toHaveLength(1);
  });
});
