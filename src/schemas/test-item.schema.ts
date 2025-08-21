import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { Document } from 'mongoose';

export type TestItemDocument = TestItem & Document;

@Schema({
  timestamps: true, // Adds createdAt and updatedAt automatically
  collection: 'test_items'
})
export class TestItem {
  @Prop({ required: true })
  name: string;

  @Prop({ required: false })
  description?: string;

  @Prop({ required: true, min: 0 })
  value: number;

  @Prop({ required: false, default: true })
  isActive: boolean;

  @Prop([String])
  tags: string[];

  @Prop({ type: Object })
  metadata?: Record<string, any>;
}

export const TestItemSchema = SchemaFactory.createForClass(TestItem);
