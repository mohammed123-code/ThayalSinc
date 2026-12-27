import { AppRole, Language, MeasurementUnit, RoleStatus } from '@prisma/client';

export interface AuthUserRole {
  role: AppRole;
  status: RoleStatus;
}

export interface AuthUser {
  id: string;
  firebaseUid: string | null;
  phoneLast4: string;
  displayName: string;
  preferredLanguage: Language;
  unitPreference: MeasurementUnit;
  roles: AuthUserRole[];
  activeRoles: AppRole[];
}
