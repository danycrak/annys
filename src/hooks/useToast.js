import { useContext } from 'react'
import { ToastContext } from '@/context/toastContextInstance.js'

/** Acceso a los avisos breves. Debe usarse dentro de <ToastProvider>. */
export function useToast() {
  const ctx = useContext(ToastContext)
  if (!ctx) throw new Error('useToast debe usarse dentro de <ToastProvider>.')
  return ctx
}
