import { createElement, useMemo, useState } from "react";
import { useSearchParams } from "react-router-dom";
import { Eye, EyeOff, Pencil, Plus, Tags } from "lucide-react";
import CategoryForm from "@/components/categories/CategoryForm.jsx";
import { iconoCategoria } from "@/components/catalog/iconoCategoria.js";
import SelectFilter from "@/components/panel/SelectFilter.jsx";
import Badge from "@/components/ui/Badge.jsx";
import Button from "@/components/ui/Button.jsx";
import ConfirmDialog from "@/components/ui/ConfirmDialog.jsx";
import DataTable from "@/components/ui/DataTable.jsx";
import PageHeader from "@/components/ui/PageHeader.jsx";
import SearchBar from "@/components/ui/SearchBar.jsx";
import {
  EmptyState,
  ErrorState,
  LoadingState,
} from "@/components/ui/States.jsx";
import { useCategorias } from "@/hooks/useCategorias.js";
import { useDatos } from "@/hooks/useDatos.js";
import { useToast } from "@/hooks/useToast.js";
import {
  createCategory,
  listCategoriesAdmin,
  mensajeErrorCategoria,
  setCategoryActive,
  updateCategory,
} from "@/services/categoriesService.js";
import { formatearFecha } from "@/utils/fechas.js";
import "@/components/panel/PanelFiltros.css";
import "./CategoriesPage.css";

const ESTADOS = [
  { valor: "todas", texto: "Todas" },
  { valor: "activas", texto: "Activas" },
  { valor: "inactivas", texto: "Inactivas" },
];

const comparable = (t) =>
  String(t ?? "")
    .toLocaleLowerCase("es")
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "");

const textoProductos = (n) => `${n} ${n === 1 ? "producto" : "productos"}`;

/** Gestión de categorías. Solo admin: ruta protegida en el frontend y RLS en la base. */
export default function CategoriesPage() {
  const [params, setParams] = useSearchParams();
  const busqueda = params.get("q") ?? "";
  const estado = ESTADOS.some((e) => e.valor === params.get("estado"))
    ? params.get("estado")
    : "todas";

  const categorias = useDatos(listCategoriesAdmin, []);
  const { recargar: recargarTienda } = useCategorias();
  const { avisar } = useToast();

  const [formulario, setFormulario] = useState(null); // { categoria: null | {...} }
  const [cambioEstado, setCambioEstado] = useState(null); // categoría a activar/desactivar
  const [procesando, setProcesando] = useState(false);

  const cambiar = (cambios) => {
    const nuevos = new URLSearchParams(params);
    for (const [k, v] of Object.entries(cambios)) {
      if (v && !(k === "estado" && v === "todas")) nuevos.set(k, v);
      else nuevos.delete(k);
    }
    setParams(nuevos, { replace: true });
  };

  const filas = useMemo(() => {
    const lista = categorias.datos ?? [];
    const q = comparable(busqueda.trim());
    return lista.filter(
      (c) =>
        (estado === "todas" || (estado === "activas") === c.active) &&
        (!q ||
          comparable(c.name).includes(q) ||
          comparable(c.description).includes(q)),
    );
  }, [categorias.datos, busqueda, estado]);

  const totalActivas = categorias.datos?.filter((c) => c.active).length ?? 0;
  const totalInactivas = (categorias.datos?.length ?? 0) - totalActivas;

  const despuesDeCambiar = () => {
    categorias.recargar();
    recargarTienda(); // menú, portada y filtros del catálogo se actualizan sin recargar la página
  };

  const guardar = async (datos) => {
    const editando = formulario.categoria;
    try {
      if (editando) await updateCategory(editando.id, datos);
      else await createCategory(datos);
    } catch (error) {
      console.error(error);
      throw new Error(mensajeErrorCategoria(error), { cause: error });
    }
    setFormulario(null);
    avisar(
      editando
        ? `Categoría «${datos.name}» actualizada.`
        : `Categoría «${datos.name}» creada.`,
      "exito",
    );
    despuesDeCambiar();
  };

  const confirmarCambioEstado = async () => {
    const c = cambioEstado;
    setProcesando(true);
    try {
      await setCategoryActive(c.id, !c.active);
      avisar(
        c.active ? `«${c.name}» desactivada.` : `«${c.name}» activada.`,
        "exito",
      );
      despuesDeCambiar();
    } catch (error) {
      console.error(error);
      avisar(mensajeErrorCategoria(error), "error");
    } finally {
      setProcesando(false);
      setCambioEstado(null);
    }
  };

  const columnas = [
    {
      clave: "name",
      titulo: "Categoría",
      principal: true,
      render: (c) => (
        <span className="cat-nombre">
          <span className="cat-nombre__icono" aria-hidden="true">
            {createElement(iconoCategoria(c), { size: 20 })}
          </span>
          {c.name}
        </span>
      ),
    },
    {
      clave: "description",
      titulo: "Descripción",
      ocultarEnMovil: true,
      render: (c) =>
        c.description || <span className="texto-tenue">Sin descripción</span>,
    },
    { clave: "totalProductos", titulo: "Productos", alinear: "derecha" },
    {
      clave: "active",
      titulo: "Estado",
      render: (c) =>
        c.active ? (
          <Badge tono="exito">Activa</Badge>
        ) : (
          <Badge tono="neutro">Inactiva</Badge>
        ),
    },
    {
      clave: "updated_at",
      titulo: "Actualizada",
      ocultarEnMovil: true,
      render: (c) => formatearFecha(c.updated_at),
    },
    {
      clave: "acciones",
      titulo: "Acciones",
      render: (c) => (
        <span className="cat-acciones">
          <Button
            variante="contorno"
            tamano="sm"
            icono={Pencil}
            onClick={() => setFormulario({ categoria: c })}
            aria-label={`Editar ${c.name}`}
          >
            Editar
          </Button>
          <Button
            variante={c.active ? "fantasma" : "secundario"}
            tamano="sm"
            icono={c.active ? EyeOff : Eye}
            onClick={() => setCambioEstado(c)}
            aria-label={`${c.active ? "Desactivar" : "Activar"} ${c.name}`}
          >
            {c.active ? "Desactivar" : "Activar"}
          </Button>
        </span>
      ),
    },
  ];

  return (
    <section>
      <PageHeader
        titulo="Gestión de categorías"
        descripcion="Las categorías activas aparecen automáticamente en el menú, la portada y los filtros del catálogo."
        acciones={
          <Button
            icono={Plus}
            onClick={() => setFormulario({ categoria: null })}
            disabled={!categorias.datos}
          >
            Nueva categoría
          </Button>
        }
      />

      <div className="barra-filtros">
        <SearchBar
          key={busqueda}
          valorInicial={busqueda}
          onBuscar={(q) => cambiar({ q })}
          placeholder="Buscar por nombre o descripción"
          etiqueta="Buscar categorías"
        />
        <SelectFilter
          etiqueta="Estado"
          valor={estado}
          opciones={ESTADOS}
          onCambiar={(v) => cambiar({ estado: v })}
        />
      </div>

      {categorias.error ? (
        <ErrorState
          onReintentar={categorias.recargar}
          titulo="No se pudieron cargar las categorías"
        />
      ) : categorias.datos === undefined ? (
        <LoadingState texto="Cargando categorías…" />
      ) : (
        <>
          <p className="texto-tenue cat-resumen" aria-live="polite">
            {totalActivas} {totalActivas === 1 ? "activa" : "activas"} ·{" "}
            {totalInactivas} {totalInactivas === 1 ? "inactiva" : "inactivas"}
            {filas.length !== categorias.datos.length &&
              ` · mostrando ${filas.length}`}
          </p>
          <div className="cat-tabla">
            <DataTable
              titulo="Categorías"
              filas={filas}
              columnas={columnas}
              vacio={
                categorias.datos.length === 0 ? (
                  <EmptyState icono={Tags} titulo="Aún no hay categorías">
                    Crea la primera con el botón «Nueva categoría».
                  </EmptyState>
                ) : (
                  <EmptyState
                    icono={Tags}
                    titulo="Ninguna categoría coincide con la búsqueda"
                  />
                )
              }
            />
          </div>
        </>
      )}

      {formulario && (
        <CategoryForm
          key={formulario.categoria?.id ?? "nueva"}
          abierto
          categoria={formulario.categoria}
          existentes={categorias.datos ?? []}
          onGuardar={guardar}
          onCerrar={() => setFormulario(null)}
        />
      )}

      <ConfirmDialog
        abierto={Boolean(cambioEstado)}
        titulo={
          cambioEstado?.active
            ? "¿Desactivar la categoría?"
            : "¿Activar la categoría?"
        }
        textoConfirmar={cambioEstado?.active ? "Sí, desactivar" : "Sí, activar"}
        peligro={Boolean(cambioEstado?.active)}
        procesando={procesando}
        onConfirmar={confirmarCambioEstado}
        onCancelar={() => setCambioEstado(null)}
      >
        {cambioEstado?.active ? (
          <>
            <p>
              «{cambioEstado.name}» dejará de aparecer en la tienda y no se
              podrá elegir para productos nuevos.
            </p>
            <p>
              {cambioEstado.totalProductos > 0
                ? `Sus ${textoProductos(cambioEstado.totalProductos)} no se borran ni cambian de categoría, pero dejarán de verse en el catálogo público mientras esté inactiva. Las ventas y el historial no cambian.`
                : "No tiene productos asociados."}
            </p>
          </>
        ) : (
          cambioEstado && (
            <p>
              «{cambioEstado.name}» volverá a aparecer en el menú, la portada y
              el catálogo
              {cambioEstado.totalProductos > 0
                ? `, junto con sus ${textoProductos(cambioEstado.totalProductos)} publicados.`
                : "."}
            </p>
          )
        )}
      </ConfirmDialog>
    </section>
  );
}
