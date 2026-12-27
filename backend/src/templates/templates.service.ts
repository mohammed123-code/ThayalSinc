import {
  ForbiddenException,
  Injectable,
  NotFoundException,
  OnModuleInit,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateTemplateDto, UpdateTemplateDto } from './dto/template.dto';

interface SeedTemplate {
  garmentCode: string;
  nameEn: string;
  nameTa: string;
  fields: {
    fieldKey: string;
    labelEn: string;
    labelTa: string;
    isRequired?: boolean;
  }[];
}

const SYSTEM_TEMPLATES: SeedTemplate[] = [
  {
    garmentCode: 'shirt',
    nameEn: 'Shirt',
    nameTa: 'சட்டை',
    fields: [
      { fieldKey: 'chest', labelEn: 'Chest', labelTa: 'மார்பு', isRequired: true },
      { fieldKey: 'waist', labelEn: 'Waist', labelTa: 'இடுப்பு' },
      { fieldKey: 'shoulder', labelEn: 'Shoulder', labelTa: 'தோள்பட்டை', isRequired: true },
      { fieldKey: 'sleeve_length', labelEn: 'Sleeve Length', labelTa: 'கை நீளம்', isRequired: true },
      { fieldKey: 'shirt_length', labelEn: 'Shirt Length', labelTa: 'சட்டை நீளம்', isRequired: true },
      { fieldKey: 'collar', labelEn: 'Collar', labelTa: 'கழுத்து' },
    ],
  },
  {
    garmentCode: 'pant',
    nameEn: 'Pant',
    nameTa: 'பேண்ட்',
    fields: [
      { fieldKey: 'waist', labelEn: 'Waist', labelTa: 'இடுப்பு', isRequired: true },
      { fieldKey: 'hip', labelEn: 'Hip', labelTa: 'இடுப்பு சுற்றளவு', isRequired: true },
      { fieldKey: 'length', labelEn: 'Length', labelTa: 'நீளம்', isRequired: true },
      { fieldKey: 'thigh', labelEn: 'Thigh', labelTa: 'தொடை' },
      { fieldKey: 'bottom', labelEn: 'Bottom', labelTa: 'கால் அடி' },
    ],
  },
  {
    garmentCode: 'blouse',
    nameEn: 'Blouse',
    nameTa: 'ரவிக்கை',
    fields: [
      { fieldKey: 'bust', labelEn: 'Bust', labelTa: 'மார்பு', isRequired: true },
      { fieldKey: 'waist', labelEn: 'Waist', labelTa: 'இடுப்பு', isRequired: true },
      { fieldKey: 'shoulder', labelEn: 'Shoulder', labelTa: 'தோள்பட்டை', isRequired: true },
      { fieldKey: 'sleeve_length', labelEn: 'Sleeve Length', labelTa: 'கை நீளம்' },
      { fieldKey: 'armhole', labelEn: 'Armhole', labelTa: 'அக்குள்' },
      { fieldKey: 'blouse_length', labelEn: 'Blouse Length', labelTa: 'ரவிக்கை நீளம்', isRequired: true },
      { fieldKey: 'front_neck', labelEn: 'Front Neck', labelTa: 'முன் கழுத்து' },
      { fieldKey: 'back_neck', labelEn: 'Back Neck', labelTa: 'பின் கழுத்து' },
    ],
  },
  {
    garmentCode: 'churidar',
    nameEn: 'Churidar',
    nameTa: 'சுடிதார்',
    fields: [
      { fieldKey: 'bust', labelEn: 'Bust', labelTa: 'மார்பு', isRequired: true },
      { fieldKey: 'waist', labelEn: 'Waist', labelTa: 'இடுப்பு', isRequired: true },
      { fieldKey: 'hip', labelEn: 'Hip', labelTa: 'இடுப்பு சுற்றளவு', isRequired: true },
      { fieldKey: 'top_length', labelEn: 'Top Length', labelTa: 'மேல் நீளம்', isRequired: true },
      { fieldKey: 'sleeve_length', labelEn: 'Sleeve Length', labelTa: 'கை நீளம்' },
      { fieldKey: 'pant_length', labelEn: 'Pant Length', labelTa: 'பேண்ட் நீளம்', isRequired: true },
      { fieldKey: 'bottom', labelEn: 'Bottom', labelTa: 'கால் அடி' },
    ],
  },
];

@Injectable()
export class TemplatesService implements OnModuleInit {
  constructor(private readonly prisma: PrismaService) {}

  async onModuleInit(): Promise<void> {
    try {
      await this.ensureSystemTemplates();
    } catch {
      // Allow unit tests or startup before DB is migrated without crashing.
    }
  }

  async ensureSystemTemplates(): Promise<void> {
    for (const tpl of SYSTEM_TEMPLATES) {
      const existing = await this.prisma.measurementTemplate.findFirst({
        where: { isSystem: true, garmentCode: tpl.garmentCode },
      });
      if (existing) continue;

      await this.prisma.measurementTemplate.create({
        data: {
          ownerTailorId: null,
          nameEn: tpl.nameEn,
          nameTa: tpl.nameTa,
          garmentCode: tpl.garmentCode,
          isSystem: true,
          isActive: true,
          fields: {
            create: tpl.fields.map((f, idx) => ({
              fieldKey: f.fieldKey,
              labelEn: f.labelEn,
              labelTa: f.labelTa,
              sortOrder: idx,
              isRequired: f.isRequired ?? false,
              isCustom: false,
              isActive: true,
            })),
          },
        },
      });
    }
  }

  async listForUser(userId: string) {
    await this.ensureSystemTemplates();
    return this.prisma.measurementTemplate.findMany({
      where: {
        isActive: true,
        OR: [{ isSystem: true }, { ownerTailorId: userId }],
      },
      include: {
        fields: {
          where: { isActive: true },
          orderBy: { sortOrder: 'asc' },
        },
      },
      orderBy: [{ isSystem: 'desc' }, { nameEn: 'asc' }],
    });
  }

  async getAccessibleTemplate(userId: string, templateId: string) {
    const template = await this.prisma.measurementTemplate.findUnique({
      where: { id: templateId },
      include: {
        fields: {
          where: { isActive: true },
          orderBy: { sortOrder: 'asc' },
        },
      },
    });
    if (!template || !template.isActive) {
      throw new NotFoundException('Measurement template not found.');
    }
    if (!template.isSystem && template.ownerTailorId !== userId) {
      throw new ForbiddenException('You do not have access to this template.');
    }
    return template;
  }

  async createCustom(tailorUserId: string, dto: CreateTemplateDto) {
    const code =
      dto.garmentCode?.trim().toLowerCase() ||
      dto.nameEn
        .trim()
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, '_')
        .slice(0, 40) ||
      'custom';

    return this.prisma.measurementTemplate.create({
      data: {
        ownerTailorId: tailorUserId,
        nameEn: dto.nameEn.trim(),
        nameTa: dto.nameTa?.trim() || dto.nameEn.trim(),
        garmentCode: code,
        isSystem: false,
        isActive: true,
        fields: {
          create: dto.fields.map((f, idx) => ({
            fieldKey: f.fieldKey,
            labelEn: f.labelEn.trim(),
            labelTa: f.labelTa?.trim() || f.labelEn.trim(),
            sortOrder: f.sortOrder ?? idx,
            isRequired: f.isRequired ?? false,
            isCustom: true,
            isActive: true,
          })),
        },
      },
      include: {
        fields: {
          where: { isActive: true },
          orderBy: { sortOrder: 'asc' },
        },
      },
    });
  }

  /**
   * Updates a custom template safely:
   * - System templates cannot be edited.
   * - Removed fields are soft-deactivated (isActive = false), never deleted,
   *   so historical measurement records remain intact.
   */
  async updateCustom(
    tailorUserId: string,
    templateId: string,
    dto: UpdateTemplateDto,
  ) {
    const existing = await this.prisma.measurementTemplate.findUnique({
      where: { id: templateId },
      include: { fields: true },
    });
    if (!existing) {
      throw new NotFoundException('Measurement template not found.');
    }
    if (existing.isSystem || existing.ownerTailorId !== tailorUserId) {
      throw new ForbiddenException(
        'Only your own custom templates can be edited.',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      await tx.measurementTemplate.update({
        where: { id: templateId },
        data: {
          ...(dto.nameEn !== undefined ? { nameEn: dto.nameEn.trim() } : {}),
          ...(dto.nameTa !== undefined ? { nameTa: dto.nameTa.trim() } : {}),
          ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
        },
      });

      if (dto.fields) {
        const incomingKeys = new Set(dto.fields.map((f) => f.fieldKey));

        // Soft-deactivate fields removed in this edit (never hard-delete).
        await tx.measurementTemplateField.updateMany({
          where: {
            templateId,
            fieldKey: { notIn: Array.from(incomingKeys) },
          },
          data: { isActive: false },
        });

        for (let idx = 0; idx < dto.fields.length; idx++) {
          const f = dto.fields[idx];
          await tx.measurementTemplateField.upsert({
            where: {
              templateId_fieldKey: {
                templateId,
                fieldKey: f.fieldKey,
              },
            },
            create: {
              templateId,
              fieldKey: f.fieldKey,
              labelEn: f.labelEn.trim(),
              labelTa: f.labelTa?.trim() || f.labelEn.trim(),
              sortOrder: f.sortOrder ?? idx,
              isRequired: f.isRequired ?? false,
              isCustom: true,
              isActive: true,
            },
            update: {
              labelEn: f.labelEn.trim(),
              labelTa: f.labelTa?.trim() || f.labelEn.trim(),
              sortOrder: f.sortOrder ?? idx,
              isRequired: f.isRequired ?? false,
              isActive: true,
            },
          });
        }
      }

      return tx.measurementTemplate.findUniqueOrThrow({
        where: { id: templateId },
        include: {
          fields: {
            where: { isActive: true },
            orderBy: { sortOrder: 'asc' },
          },
        },
      });
    });
  }
}
