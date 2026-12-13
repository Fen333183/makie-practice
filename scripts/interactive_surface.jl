# Интерактивный рисунок для раздела 2.5: поверхность и слайдер выбора года.
# Нужные пакеты: GLMakie, WGLMakie, Bonito, CSV, DataFrames.
# BACKEND = :GL открывает окно, :WGL открывает страницу в браузере (http://127.0.0.1:8080).
# Для каждого бэкенда запускайте в новом REPL.

const BACKEND    = :WGL          # :GL (окно) или :WGL (браузер)

const DATA_FILE  = joinpath(@__DIR__, "..", "data", "volgograd_2015_2024.csv")
const OUT_DIR    = joinpath(@__DIR__, "..", "figures")

const TEMP_COL   = 2
const START_YEAR = 2022         # год, с которого стартует слайдер
const MONTHS     = ["янв", "фев", "мар", "апр", "май", "июн",
                    "июл", "авг", "сен", "окт", "ноя", "дек"]

if BACKEND == :GL
    using GLMakie
else
    using WGLMakie
    using Bonito
end
using CSV, DataFrames, Dates, Statistics

# матрица со средними температурами по месяцам и годам
function load_matrix(path)
    lines = readlines(path)
    hdr = findfirst(l -> (s = lowercase(strip(l));
                          startswith(s, "time") || startswith(s, "date")), lines)
    hdr === nothing && error("Не найдена строка заголовка (time/date) в $path")
    raw = CSV.read(path, DataFrame; header = hdr)
    dates = Date.(first.(string.(raw[!, 1]), 10))
    temp = Float64.(coalesce.(raw[!, TEMP_COL], NaN))
    yv, mv = year.(dates), month.(dates)
    years = sort(unique(yv))
    Z = fill(NaN, 12, length(years))
    for (j, y) in enumerate(years), m in 1:12
        idx = (yv .== y) .& (mv .== m) .& .!isnan.(temp)
        any(idx) && (Z[m, j] = mean(temp[idx]))
    end
    return years, Z
end

# рисунок со слайдером: при смене года графики обновляются сами
function build_figure(years, Z)
    valid = Z[.!isnan.(Z)]
    lim = ceil(maximum(abs, valid))
    mean_curve = [mean(filter(!isnan, Z[m, :])) for m in 1:12]
    start_idx = something(findfirst(==(START_YEAR), years), 1)

    fig = Figure(size = (1100, 560), figure_padding = (70, 20, 20, 20))

    # слева поверхность
    ax3 = Axis3(fig[1, 1];
        xlabel = "Месяц", ylabel = "Год", zlabel = "Температура, °C",
        xticks = (1:2:11, MONTHS[1:2:11]),
        yticks = years[1]:2:years[end],
        zlabeloffset = 50, elevation = π / 6)
    sf = surface!(ax3, 1:12, years, Z;
        colormap = :coolwarm, colorrange = (-lim, lim), shading = NoShading)
    Colorbar(fig[1, 2], sf; label = "Температура, °C")

    # слайдер выбора года
    sg = SliderGrid(fig[2, 1:3],
        (label = "Год", range = 1:length(years),
         format = i -> string(years[i]), startvalue = start_idx))
    idx = sg.sliders[1].value                      # номер выбранного года

    # данные для выбранного года
    selected = lift(i -> Z[:, i], idx)
    title = lift(i -> "Средняя температура по месяцам, $(years[i]) год", idx)
    marker = lift(i -> Point3f.(1:12, years[i], Z[:, i] .+ 0.3), idx)

    # линия выбранного года на поверхности
    lines!(ax3, marker; color = :black, linewidth = 4)

    # справа график выбранного года и среднее за период
    ax2 = Axis(fig[1, 3];
        xlabel = "Месяц", ylabel = "Температура, °C",
        xticks = (1:12, MONTHS), xticklabelrotation = π / 4, title = title)
    lines!(ax2, 1:12, mean_curve; color = :gray50, linestyle = :dash,
           label = "Среднее 2015–2024")
    lines!(ax2, 1:12, selected; color = :crimson, linewidth = 3,
           label = "Выбранный год")
    scatter!(ax2, 1:12, selected; color = :crimson)
    ylims!(ax2, minimum(valid) - 2, maximum(valid) + 2)
    axislegend(ax2; position = :lt)

    colsize!(fig.layout, 1, Relative(0.5))
    colgap!(fig.layout, 2, 50)
    return fig
end

# запуск
years, Z = load_matrix(DATA_FILE)

if BACKEND == :GL
    fig = build_figure(years, Z)
    display(fig)                                   # откроется окно
    mkpath(OUT_DIR)
    save(joinpath(OUT_DIR, "interactive_glmakie.png"), fig; px_per_unit = 2)
    println("Рисунок сохранен в папку: ", OUT_DIR)
else
    # WGLMakie: запускаем локальный сервер, страница открывается в браузере
    app = Bonito.App() do session
        return build_figure(years, Z)
    end
    server = Bonito.Server(app, "127.0.0.1", 8080)
    println("Откройте в браузере: http://127.0.0.1:8080")
end
