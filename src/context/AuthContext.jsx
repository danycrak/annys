import { useCallback, useEffect, useMemo, useState } from 'react'
import { AuthContext } from '@/context/authContextInstance.js'
import * as authService from '@/services/authService.js'
import { getMyProfile } from '@/services/profileService.js'

/**
 * Estado global de autenticación.
 *
 * status:
 *   'cargando'   comprobando sesión o leyendo el perfil
 *   'sin-sesion' nadie conectado
 *   'sin-perfil' sesión válida pero sin fila en profiles
 *   'inactivo'   perfil con active = false
 *   'error'      no se pudo leer el perfil (red, etc.)
 *   'activo'     sesión + perfil activo: puede entrar a su panel
 *
 * El rol se lee SIEMPRE de public.profiles con la sesión del usuario (RLS).
 */
export function AuthProvider({ children }) {
  // undefined = todavía no sabemos si hay sesión; null = no hay.
  const [session, setSession] = useState(undefined)
  // Perfil asociado a un userId concreto, para no mezclar perfiles entre sesiones.
  const [perfilEstado, setPerfilEstado] = useState({ userId: null, data: null, error: null })
  const [recuperacion, setRecuperacion] = useState(false)
  const [recarga, setRecarga] = useState(0)

  // 1. Sesión inicial + suscripción a cambios (login, logout, renovación, recuperación).
  useEffect(() => {
    let activo = true
    authService
      .getSession()
      .then((s) => activo && setSession(s ?? null))
      .catch(() => activo && setSession(null))

    const cancelar = authService.onAuthStateChange((evento, nuevaSesion) => {
      // Sin llamadas a Supabase dentro de este callback (evita bloqueos de supabase-js):
      // solo se actualiza el estado; el perfil se lee en el efecto de abajo.
      setSession(nuevaSesion ?? null)
      if (evento === 'PASSWORD_RECOVERY') setRecuperacion(true)
      if (evento === 'SIGNED_OUT') setRecuperacion(false)
    })
    return () => {
      activo = false
      cancelar()
    }
  }, [])

  const userId = session?.user?.id ?? null

  // 2. Perfil del usuario conectado (se vuelve a leer al cambiar de usuario o al pedir recarga).
  useEffect(() => {
    if (!userId) return undefined
    let activo = true
    getMyProfile(userId)
      .then((data) => activo && setPerfilEstado({ userId, data, error: null }))
      .catch((error) => activo && setPerfilEstado({ userId, data: null, error }))
    return () => {
      activo = false
    }
  }, [userId, recarga])

  // 3. Al volver a la pestaña, se relee el perfil: si el admin lo desactivó, se nota enseguida.
  useEffect(() => {
    if (!userId) return undefined
    const alVolver = () => {
      if (document.visibilityState === 'visible') setRecarga((n) => n + 1)
    }
    document.addEventListener('visibilitychange', alVolver)
    return () => document.removeEventListener('visibilitychange', alVolver)
  }, [userId])

  const perfilCargado = userId !== null && perfilEstado.userId === userId
  const profile = perfilCargado ? perfilEstado.data : null

  let status
  if (session === undefined) status = 'cargando'
  else if (!session) status = 'sin-sesion'
  else if (!perfilCargado) status = 'cargando'
  else if (perfilEstado.error) status = 'error'
  else if (!profile) status = 'sin-perfil'
  else if (!profile.active) status = 'inactivo'
  else status = 'activo'

  const signIn = useCallback(async (email, password) => {
    const nueva = await authService.signIn(email, password)
    setSession(nueva)
    return nueva
  }, [])

  const signOut = useCallback(async () => {
    try {
      await authService.signOut()
    } finally {
      // Aunque falle la red, se limpia el estado local.
      setSession(null)
      setPerfilEstado({ userId: null, data: null, error: null })
      setRecuperacion(false)
    }
  }, [])

  const refreshProfile = useCallback(() => setRecarga((n) => n + 1), [])

  /** Reemplaza el perfil en memoria tras guardarlo (evita una lectura extra). */
  const setProfile = useCallback(
    (data) => setPerfilEstado((prev) => (prev.userId === data?.id ? { ...prev, data } : prev)),
    [],
  )

  const valor = useMemo(
    () => ({
      session,
      user: session?.user ?? null,
      profile,
      role: status === 'activo' ? profile.role : null,
      status,
      isAuthenticated: status === 'activo',
      isAdmin: status === 'activo' && profile.role === 'admin',
      loading: status === 'cargando',
      passwordRecovery: recuperacion,
      signIn,
      signOut,
      refreshProfile,
      setProfile,
      requestPasswordReset: authService.requestPasswordReset,
      updatePassword: authService.updatePassword,
    }),
    [session, profile, status, recuperacion, signIn, signOut, refreshProfile, setProfile],
  )

  return <AuthContext.Provider value={valor}>{children}</AuthContext.Provider>
}
