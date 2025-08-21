import {
  Controller,
  Get,
  Post,
  Body,
  Patch,
  Param,
  Delete,
  Query,
  HttpCode,
  HttpStatus,
  ValidationPipe,
} from '@nestjs/common';
import { TestItemsService } from './test-items.service';
import { CreateTestItemDto, UpdateTestItemDto } from '../dto/test-item.dto';

@Controller('test-items')
export class TestItemsController {
  constructor(private readonly testItemsService: TestItemsService) {}

  // DATABASE CONNECTION TEST
  // @Get('connection/test')
  // async testConnection() {
  //   return this.testItemsService.testConnection();
  // }

  // GET STATISTICS
  @Get('stats')
  async getStats() {
    return this.testItemsService.getStats();
  }

  // SEARCH
  @Get('search')
  async search(@Query('q') query: string) {
    if (!query) {
      return { message: 'Query parameter "q" is required' };
    }
    return this.testItemsService.search(query);
  }

  // CREATE SINGLE ITEM
  @Post()
  @HttpCode(HttpStatus.CREATED)
  async create(@Body(ValidationPipe) createTestItemDto: CreateTestItemDto) {
    return {
      message: 'Test item created successfully',
      data: await this.testItemsService.create(createTestItemDto),
    };
  }

  // CREATE MULTIPLE ITEMS (BULK TEST)
  @Post('bulk')
  @HttpCode(HttpStatus.CREATED)
  async createMany(@Body(ValidationPipe) items: CreateTestItemDto[]) {
    return {
      message: `${items.length} test items created successfully`,
      data: await this.testItemsService.createMany(items),
    };
  }

  // CREATE SAMPLE DATA FOR TESTING
  @Post('seed')
  @HttpCode(HttpStatus.CREATED)
  async seedTestData() {
    const sampleData: CreateTestItemDto[] = [
      {
        name: 'Test Item 1',
        description: 'This is a test item for database read/write operations',
        value: 100,
        isActive: true,
        tags: ['test', 'database', 'mongodb'],
        metadata: { category: 'testing', priority: 'high' },
      },
      {
        name: 'Sample Product',
        description: 'Sample product for e-commerce testing',
        value: 29.99,
        isActive: true,
        tags: ['product', 'ecommerce', 'sample'],
        metadata: { category: 'products', sku: 'PROD-001' },
      },
      {
        name: 'Demo Entry',
        description: 'Demo entry for API testing',
        value: 0,
        isActive: false,
        tags: ['demo', 'api'],
        metadata: { category: 'demo', version: '1.0' },
      },
      {
        name: 'Performance Test',
        value: 999.99,
        isActive: true,
        tags: ['performance', 'test'],
        metadata: { category: 'performance', load: 'high' },
      },
      {
        name: 'Analytics Data',
        description: 'Sample analytics data point',
        value: 42,
        isActive: true,
        tags: ['analytics', 'data'],
        metadata: { category: 'analytics', timestamp: new Date().toISOString() },
      },
    ];

    return {
      message: 'Sample test data created successfully',
      data: await this.testItemsService.createMany(sampleData),
    };
  }

  // READ ALL ITEMS
  @Get()
  async findAll(@Query('limit') limit?: string) {
    const limitNum = limit ? parseInt(limit, 10) : 100;
    return {
      message: 'Test items retrieved successfully',
      data: await this.testItemsService.findAll(limitNum),
    };
  }

  // READ ONE ITEM
  @Get(':id')
  async findOne(@Param('id') id: string) {
    return {
      message: 'Test item retrieved successfully',
      data: await this.testItemsService.findOne(id),
    };
  }

  // UPDATE ITEM
  @Patch(':id')
  async update(
    @Param('id') id: string,
    @Body(ValidationPipe) updateTestItemDto: UpdateTestItemDto,
  ) {
    return {
      message: 'Test item updated successfully',
      data: await this.testItemsService.update(id, updateTestItemDto),
    };
  }

  // DELETE ITEM
  @Delete(':id')
  @HttpCode(HttpStatus.OK)
  async remove(@Param('id') id: string) {
    return this.testItemsService.remove(id);
  }

  // DELETE ALL ITEMS (FOR TESTING CLEANUP)
  @Delete('cleanup/all')
  @HttpCode(HttpStatus.OK)
  async removeAll() {
    // This is a dangerous operation, only for testing
    const stats = await this.testItemsService.getStats();
    // Note: You might want to implement a proper cleanup method in service
    return {
      message: `Found ${stats.totalItems} items. Use individual delete endpoints for safety.`,
      warning: 'Bulk delete not implemented for safety reasons.',
      stats,
    };
  }
}
