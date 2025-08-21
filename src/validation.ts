import * as Joi from 'joi';

export const validationSchema = Joi.object({
  NODE_ENV: Joi.string().valid('development', 'staging', 'production').default('staging'),
  PORT: Joi.number().default(3000),

  MONGODB_URI: Joi.string().uri().required(),
  MONGODB_DB_NAME: Joi.string().required(),
  MONGODB_USERNAME: Joi.string().required(),
  MONGODB_PASSWORD: Joi.string().required(),
});
