import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { MongooseModule } from '@nestjs/mongoose';
import { validationSchema } from './validation';
import { TestItemsController } from './test-items/test-items.controller';
import { TestItemsService } from './test-items/test-items.service';
import { TestItem, TestItemSchema } from './schemas/test-item.schema';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { HealthController } from './health.controller';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: ['.app.env.staging', '.env', '.env.staging'],
      validationSchema,
    }),
    MongooseModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (cfg: ConfigService) => ({
        uri: cfg.get<string>('MONGODB_URI'),
        dbName: cfg.get<string>('MONGODB_DB_NAME'),
        serverSelectionTimeoutMS: 10000,
        retryWrites: true,
        w: 'majority',
      }),
    }),
    MongooseModule.forFeature([{ name: TestItem.name, schema: TestItemSchema }]),
  ],
  controllers: [AppController, HealthController, TestItemsController],
  providers: [AppService, TestItemsService],
})
export class AppModule {}
