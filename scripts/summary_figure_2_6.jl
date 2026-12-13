# Рисунок 2.11: шесть графиков на одной фигуре.
# Нужные пакеты: CairoMakie, CSV, DataFrames.
# Запускать в новом REPL (не там, где был GLMakie или WGLMakie).

using CairoMakie
using CSV, DataFrames, Dates, Statistics

const DATA_FILE  = joinpath(@__DIR__, "..", "data", "volgograd_2015_2024.csv")
const OUT_DIR    = joinpath(@__DIR__, "..", "figures")
const TEMP_COL   = 2     # столбец с температурой
const HUM_COL    = 3     # столбец с влажностью
const YEAR_SHOWN = 2023  # год для линейного графика
const CMAP       = :coolwarm

const MONTHS = ["янв", "фев", "мар", "апр", "май", "июн",
                "июл", "авг", "сен", "окт", "ноя", "дек"]

const MONTH_STARTS = [1, 32, 60, 91, 121, 152, 182, 213,
                      244, 274, 305, 335]

set_theme!(theme_light())
update_theme!(fontsize = 15)

# число с запятой: 10.8 -> 10,8
fmt(x; d = 1) = replace(string(round(x; digits = d)), "." => ",")

# чтение данных

function load_data(path)
    lines = readlines(path)

    hdr = findfirst(l -> (s = lowercase(strip(l));
                          startswith(s, "time") || startswith(s, "date")), lines)

    hdr === nothing && error("Не найдена строка заголовка (time/date) в $path")

    raw = CSV.read(path, DataFrame; header = hdr)

    df = DataFrame(
        date = Date.(first.(string.(raw[!, 1]), 10)),
        temp = raw[!, TEMP_COL],
        hum  = raw[!, HUM_COL],
    )

    dropmissing!(df)

    df.temp = Float64.(df.temp)
    df.hum  = Float64.(df.hum)

    return df
end

# матрица средних температур

function monthly_matrix(df)
    yv, mv = year.(df.date), month.(df.date)
    years = sort(unique(yv))

    Z = fill(NaN, 12, length(years))

    for (j, y) in enumerate(years), m in 1:12
        idx = (yv .== y) .& (mv .== m)
        any(idx) && (Z[m, j] = mean(df.temp[idx]))
    end

    return years, Z
end

# скользящее среднее (7 суток)

function movavg(v, w = 7)
    n, h = length(v), w ÷ 2

    return [mean(v[max(1, i - h):min(n, i + h)]) for i in 1:n]
end

# сглаживание и сетка для линий уровня

function box3(C)
    n, m = size(C)
    S = zeros(n, m)

    for i in 1:n, j in 1:m
        s, c = 0.0, 0

        for di in -1:1, dj in -1:1
            ii, jj = i + di, j + dj

            if 1 <= ii <= n && 1 <= jj <= m
                s += C[ii, jj]
                c += 1
            end
        end

        S[i, j] = s / c
    end

    return S
end

function density_grid(t, h; nb = 40, smooth = 2)
    te = range(minimum(t), maximum(t); length = nb + 1)
    he = range(minimum(h), maximum(h); length = nb + 1)

    C = zeros(nb, nb)

    for (ti, hi) in zip(t, h)
        i = clamp(searchsortedlast(te, ti), 1, nb)
        j = clamp(searchsortedlast(he, hi), 1, nb)

        C[i, j] += 1
    end

    for _ in 1:smooth
        C = box3(C)
    end

    tc = collect((te[1:end-1] .+ te[2:end]) ./ 2)
    hc = collect((he[1:end-1] .+ he[2:end]) ./ 2)

    return tc, hc, C
end

# итоговый рисунок

function build_summary(df)
    years, Z = monthly_matrix(df)

    lim = ceil(maximum(abs, Z[.!isnan.(Z)]))

    yv = year.(df.date)
    doy = dayofyear.(df.date)
    sel = yv .== YEAR_SHOWN

    clim = movavg([mean(df.temp[doy .== d]) for d in 1:365])

    month_mean = [mean(filter(!isnan, Z[m, :])) for m in 1:12]
    m_all = mean(df.temp)

    fig = Figure(size = (1400, 850))

    # линейный график

    ga = GridLayout(fig[1, 1])

    axa = Axis(ga[1, 1];
        title = "Температура воздуха в $(YEAR_SHOWN) г.",
        xlabel = "Месяц",
        ylabel = "Температура, °C",
        xticks = (MONTH_STARTS, MONTHS),
        xticklabelrotation = π / 4)

    lines!(axa, doy[sel], df.temp[sel];
        color = :steelblue,
        linewidth = 1,
        label = "$(YEAR_SHOWN) год")

    lines!(axa, 1:365, clim;
        color = :crimson,
        linewidth = 3,
        label = "Среднее 2015–2024")

    axislegend(axa; position = :cb)

    # гистограмма
    # среднее вынесено в заголовок, чтобы не закрывать столбцы

    gb = GridLayout(fig[1, 2])

    axb = Axis(gb[1, 1];
        title = "Распределение температуры\nСреднее значение: $(fmt(m_all)) °C",
        titlesize = 14,
        xlabel = "Температура, °C",
        ylabel = "Число суток")

    hist!(axb, df.temp;
        bins = 30,
        color = (:steelblue, 0.85),
        strokewidth = 1,
        strokecolor = :black)

    vlines!(axb, m_all;
        color = :crimson,
        linestyle = :dash,
        linewidth = 3)

    # столбчатая диаграмма

    gc = GridLayout(fig[1, 3])

    axc = Axis(gc[1, 1];
        title = "Средняя температура по месяцам",
        xlabel = "Месяц",
        ylabel = "Температура, °C",
        xticks = (1:12, MONTHS),
        xticklabelrotation = π / 4)

    barplot!(axc, 1:12, month_mean;
        color = month_mean,
        colormap = CMAP,
        colorrange = (-lim, lim),
        strokewidth = 1,
        strokecolor = :black)

    # тепловая карта

    gd = GridLayout(fig[2, 1])

    axd = Axis(gd[1, 1];
        title = "Температура по месяцам и годам",
        xlabel = "Месяц",
        ylabel = "Год",
        xticks = (1:12, MONTHS),
        xticklabelrotation = π / 4,
        yticks = years[1]:3:years[end])

    heatmap!(axd, 1:12, years, Z;
        colormap = CMAP,
        colorrange = (-lim, lim),
        nan_color = :gray85)

    # линии уровня

    ge = GridLayout(fig[2, 2])

    axe = Axis(ge[1, 1];
        title = "Температура и влажность",
        xlabel = "Температура, °C",
        ylabel = "Влажность, %")

    tc, hc, C = density_grid(df.temp, df.hum)

    cf = contourf!(axe, tc, hc, C;
        levels = 8,
        colormap = :YlGnBu)

    contour!(axe, tc, hc, C;
        levels = 8,
        color = :black,
        linewidth = 0.5)

    Colorbar(ge[1, 2], cf;
        label = "Плотность, суток на ячейку")

    # поверхность

    gf = GridLayout(fig[2, 3])

    axf = Axis3(gf[1, 1];
        title = "Поверхность температуры",
        xlabel = "Месяц",
        ylabel = "Год",
        zlabel = "Температура, °C",
        xticks = (1:3:10, MONTHS[1:3:10]),
        yticks = years[1]:3:years[end],
        zlabeloffset = 45,
        elevation = π / 6)

    surface!(axf, 1:12, years, Z;
        colormap = CMAP,
        colorrange = (-lim, lim),
        shading = NoShading)

    # общая цветовая шкала

    Colorbar(fig[3, 1:3];
        colormap = CMAP,
        limits = (-lim, lim),
        vertical = false,
        flipaxis = false,
        width = Relative(0.4),
        label = "Средняя температура, °C")

    return fig
end

# запуск

function main()
    df = load_data(DATA_FILE)

    mkpath(OUT_DIR)

    fig = build_summary(df)

    save(joinpath(OUT_DIR, "summary_multipanel.pdf"), fig)
    save(joinpath(OUT_DIR, "summary_multipanel.png"), fig; px_per_unit = 2)

    # числа для текста
    sel = year.(df.date) .== YEAR_SHOWN

    imax, imin = argmax(df.temp), argmin(df.temp)

    println("Записей: ", nrow(df))
    println("Средняя температура за период: ", fmt(mean(df.temp)), " °C")

    println("Самые теплые сутки: ",
        df.date[imax], " (", fmt(df.temp[imax]), " °C)")

    println("Самые холодные сутки: ",
        df.date[imin], " (", fmt(df.temp[imin]), " °C)")

    println(YEAR_SHOWN, " год: от ",
        fmt(minimum(df.temp[sel])), " до ",
        fmt(maximum(df.temp[sel])), " °C")

    println("Коэффициент корреляции температура-влажность: ",
        fmt(cor(df.temp, df.hum); d = 2))

    println("Рисунки сохранены в папку: ", OUT_DIR)
end

main()
