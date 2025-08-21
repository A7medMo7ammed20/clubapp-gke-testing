import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { TestItem, TestItemDocument } from '../schemas/test-item.schema';
import { CreateTestItemDto, UpdateTestItemDto } from '../dto/test-item.dto';

@Injectable()
export class TestItemsService {
  constructor(
    @InjectModel(TestItem.name) private testItemModel: Model<TestItemDocument>,
  ) {}

  // CREATE - Test database write
  async create(createTestItemDto: CreateTestItemDto): Promise<TestItem> {
    console.log('createTestItemDto', createTestItemDto);
    const createdItem = new this.testItemModel({
      ...createTestItemDto,
      metadata: {
        ...createTestItemDto.metadata,
        createdBy: 'nestjs-test',
        testTimestamp: new Date().toISOString(),
      },
    });
    return createdItem.save();
  }

  // READ ALL - Test database read
  async findAll(limit = 100): Promise<TestItem[]> {
    return this.testItemModel.find().limit(limit).sort({ createdAt: -1 }).exec();
  }

  // READ ONE - Test database read by ID
  async findOne(id: string): Promise<TestItem> {
    const item = await this.testItemModel.findById(id).exec();
    if (!item) {
      throw new NotFoundException(`Test item with ID ${id} not found`);
    }
    return item;
  }

  // UPDATE - Test database update
  async update(id: string, updateTestItemDto: UpdateTestItemDto): Promise<TestItem> {
    const updatedItem = await this.testItemModel
      .findByIdAndUpdate(
        id,
        {
          ...updateTestItemDto,
          metadata: {
            ...updateTestItemDto.metadata,
            lastUpdatedBy: 'nestjs-test',
            lastUpdateTimestamp: new Date().toISOString(),
          },
        },
        { new: true, runValidators: true }
      )
      .exec();

    if (!updatedItem) {
      throw new NotFoundException(`Test item with ID ${id} not found`);
    }
    return updatedItem;
  }

  // DELETE - Test database delete
  async remove(id: string): Promise<{ message: string; deletedItem: TestItem }> {
    const deletedItem = await this.testItemModel.findByIdAndDelete(id).exec();
    if (!deletedItem) {
      throw new NotFoundException(`Test item with ID ${id} not found`);
    }
    return {
      message: `Test item '${deletedItem.name}' successfully deleted`,
      deletedItem,
    };
  }

  // BULK OPERATIONS - Test database performance
  async createMany(items: CreateTestItemDto[]): Promise<TestItem[]> {
    const enhancedItems = items.map(item => ({
      ...item,
      metadata: {
        ...item.metadata,
        createdBy: 'nestjs-bulk-test',
        testTimestamp: new Date().toISOString(),
      },
    }));
    const result = await this.testItemModel.insertMany(enhancedItems);
    return result.map(item => item.toObject());
  }

  // SEARCH - Test database queries
  async search(query: string): Promise<TestItem[]> {
    return this.testItemModel
      .find({
        $or: [
          { name: { $regex: query, $options: 'i' } },
          { description: { $regex: query, $options: 'i' } },
          { tags: { $in: [new RegExp(query, 'i')] } },
        ],
      })
      .limit(50)
      .sort({ createdAt: -1 })
      .exec();
  }

  // COUNT - Test database aggregation
  async getStats(): Promise<{
    totalItems: number;
    activeItems: number;
    totalValue: number;
    averageValue: number;
  }> {
    const stats = await this.testItemModel.aggregate([
      {
        $group: {
          _id: null,
          totalItems: { $sum: 1 },
          activeItems: { $sum: { $cond: ['$isActive', 1, 0] } },
          totalValue: { $sum: '$value' },
          averageValue: { $avg: '$value' },
        },
      },
    ]);

    return stats[0] || {
      totalItems: 0,
      activeItems: 0,
      totalValue: 0,
      averageValue: 0,
    };
  }

  // // DATABASE CONNECTION TEST
  // async testConnection(): Promise<{ status: string; details: any }> {
  //   try {
  //     await this.testItemModel.db.admin().ping();
      
  //     return {
  //       status: 'Connected successfully',
  //       details: {
  //         database: this.testItemModel.db.name,
  //         readyState: this.testItemModel.db.readyState,
  //         connectionString: 'mongodb+srv://***:***@clubapp-atlas-staging.eznzog.mongodb.net',
  //         timestamp: new Date().toISOString(),
  //       },
  //     };
  //   } catch (error) {
  //     return {
  //       status: 'Connection failed',
  //       details: { error: error.message },
  //     };
  //   }
  // }
}
