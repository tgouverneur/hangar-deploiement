import { Page } from '@playwright/test';

/** Le menu principal et le titre de ses sections (h2 de hds-sidenav). */
export const menu = (page: Page) => page.getByRole('navigation', { name: 'Main' });
export const sections = (page: Page) => menu(page).getByRole('heading', { level: 2 });
