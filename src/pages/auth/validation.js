// Validaciones de los formularios de acceso (la base de datos y Supabase validan de nuevo).
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/

export function validarCorreo(valor) {
  if (!valor.trim()) return 'Escribe tu correo.'
  if (!EMAIL.test(valor.trim())) return 'Escribe un correo válido (ej.: nombre@correo.com).'
  return null
}

export function validarNuevaPassword(valor) {
  if (!valor) return 'Escribe una contraseña.'
  if (valor.length < 8) return 'Usa al menos 8 caracteres.'
  if (!/[A-Za-z]/.test(valor) || !/[0-9]/.test(valor)) return 'Combina letras y números.'
  return null
}
