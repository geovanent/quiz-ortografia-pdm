import { ContentService } from '../content/content.service';
import { badRequest, isOffensiveName, Json } from './rules';

export const avatars = ['cecilia', 'clarice', 'graciliano', 'verissimo'];
const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
export const minPasswordLength = 4;
export const maxNameLength = 30;
export const classCodePattern = /^[A-Z0-9]{3,12}$/;

const asMap = (body: unknown): Json =>
  body && typeof body === 'object' && !Array.isArray(body) ? (body as Json) : {};

export function readName(content: ContentService, body: unknown): string {
  const raw = asMap(body).name;
  const name = typeof raw === 'string' ? raw.trim().replace(/\s+/g, ' ') : '';
  if (name.length === 0) throw badRequest('Informe seu nome.');
  if (name.length > maxNameLength) {
    throw badRequest(`O nome deve ter no máximo ${maxNameLength} caracteres.`);
  }
  if (isOffensiveName(name, content.blockedNames)) {
    throw badRequest('Este nome não é permitido. Escolha outro, sem palavrões.');
  }
  return name;
}

export function readAvatar(body: unknown): string {
  const avatar = asMap(body).avatar;
  if (typeof avatar !== 'string' || !avatars.includes(avatar)) {
    throw badRequest(`Escolha um personagem: ${avatars.join(', ')}.`);
  }
  return avatar;
}

export function readStarterAvatar(content: ContentService, body: unknown): string {
  const avatar = readAvatar(body);
  const starters: string[] = content.economy.starterAvatars;
  if (!starters.includes(avatar)) {
    throw badRequest(`Comece com um destes personagens: ${starters.join(', ')}.`);
  }
  return avatar;
}

export function readCredentials(body: unknown): { email: string; password: string } {
  const { email, password } = asMap(body);
  if (typeof email !== 'string' || !emailPattern.test(email.trim())) {
    throw badRequest('Informe um e-mail válido.');
  }
  if (typeof password !== 'string' || password.length < minPasswordLength) {
    throw badRequest(`A senha deve ter pelo menos ${minPasswordLength} caracteres.`);
  }
  return { email: email.trim().toLowerCase(), password };
}
