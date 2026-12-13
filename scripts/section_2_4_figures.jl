# Рисунки 2.6-2.8: тепловая карта, линии уровня и поверхность.
# Нужные пакеты: CairoMakie, CSV, DataFrames.

using CSV
using DataFrames
using Dates
using Statistics
using CairoMakie

# настройки

# файл с данными
const DATA_FILE = joinpath(@__DIR__, "..", "data", "volgograd_2015_2024.csv")

# папка для рисунков
const OUT_DIR = joinpath(@__DIR__, "..", "figures")

# номера столбцов в CSV
const TEMP_COL = 2
const HUM_COL = 3

# цвета
const CMAP = :coolwarm

# названия месяцев
const MONTHS = [
    "Январь", "Февраль", "Март", "Апрель",
    "Май", "Июнь", "Июль", "Август",
    "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"
]

# светлая тема
set_theme!(theme_light())
update_theme!(fontsize = 14)

# чтение данных

function load_data(path)

    lines = readlines(path)

    # ищем строку с названиями столбцов
    hdr = findfirst(
        l -> begin
            s = lowercase(strip(l))
            startswith(s, "time") || startswith(s, "date")
        end,
        lines
    )

    hdr === nothing && error("Не найдена строка заголовка CSV")

    # читаем таблицу
    raw = CSV.read(path, DataFrame; header = hdr)

    # оставляем нужные столбцы
    df = DataFrame(
        date = Date.(first.(string.(raw[!, 1]), 10)),
        temp = raw[!, TEMP_COL],
        hum = raw[!, HUM_COL]
    )

    # убираем пропуски
    dropmissing!(df)

    # переводим в числа
    df.temp = Float64.(df.temp)
    df.hum = Float64.(df.hum)

    return df
end

# матрица: средняя температура по месяцам и годам

function monthly_matrix(df)

    # годы и месяцы
    yv = year.(df.date)
    mv = month.(df.date)

    years = sort(unique(yv))

    # матрица 12 x число лет
    Z = fill(NaN, 12, length(years))

    # считаем среднее для каждого месяца
    for (j, y) in enumerate(years), m in 1:12

        idx = (yv .== y) .& (mv .== m)

        if any(idx)
            Z[m, j] = mean(df.temp[idx])
        end

    end

    return years, Z
end

# рисунок 2.6, тепловая карта

function fig_heatmap(years, Z, lim)

    fig = Figure(size = (560, 420))

    ax = Axis(fig[1, 2],
        title = "Средняя температура по месяцам и годам",
        xlabel = "Месяц",
        ylabel = "Год",
        xticks = (1:12, MONTHS),
        yticks = (years, string.(years)),
        xticklabelrotation = π / 4
    )

    # тепловая карта
    hm = heatmap!(
        ax,
        1:12,
        years,
        Z,
        colormap = CMAP,
        colorrange = (-lim, lim),
        nan_color = :gray85
    )

    # шкала
    Colorbar(
        fig[1, 3],
        hm,
        label = "Средняя температура, °C"
    )

    # место слева
    colsize!(fig.layout, 1, 28)

    # расстояния между элементами
    colgap!(fig.layout, 1, 0)
    colgap!(fig.layout, 2, 10)

    return fig
end

# сглаживание

function box3(C)

    n, m = size(C)

    S = zeros(n, m)

    for i in 1:n, j in 1:m

        s = 0.0
        c = 0

        # смотрим соседние ячейки
        for di in -1:1, dj in -1:1

            ii = i + di
            jj = j + dj

            if 1 <= ii <= n && 1 <= jj <= m

                s += C[ii, jj]
                c += 1

            end
        end

        S[i, j] = s / c

    end

    return S
end

# сетка плотности для линий уровня

function density_grid(t, h; nb = 40, smooth = 2)

    # границы по температуре
    tmin, tmax = extrema(t)

    # небольшой запас
    tpad = (tmax - tmin) * 0.08

    te = range(
        tmin - tpad,
        tmax + tpad,
        length = nb + 1
    )

    # границы по влажности
    hmin, hmax = extrema(h)

    # небольшой запас
    hpad = (hmax - hmin) * 0.08

    he = range(
    max(0.0, hmin - hpad),
    hmax + hpad,
    length = nb + 1
    )

    C = zeros(nb, nb)

    # считаем сутки в каждой ячейке
    for (ti, hi) in zip(t, h)

        i = clamp(searchsortedlast(te, ti), 1, nb)
        j = clamp(searchsortedlast(he, hi), 1, nb)

        C[i, j] += 1

    end

    # сглаживаем
    for _ in 1:smooth
        C = box3(C)
    end

    # центры ячеек
    tc = collect(
        (te[1:end-1] .+ te[2:end]) ./ 2
    )

    hc = collect(
        (he[1:end-1] .+ he[2:end]) ./ 2
    )

    return tc, hc, C
end

# рисунок 2.7, линии уровня

function fig_contour(df)

    tc, hc, C = density_grid(
        df.temp,
        df.hum
    )

    fig = Figure(
        size = (700, 480),
        figure_padding = (70, 55, 50, 30)
    )

    ax = Axis(fig[1, 1],
        xlabel = "Температура, °C",
        ylabel = "Влажность, %",
        ylabelpadding = 8
    )

    # закрашенные области
    cf = contourf!(
        ax,
        tc,
        hc,
        C,
        levels = 8,
        colormap = :YlGnBu
    )

    # линии
    contour!(
        ax,
        tc,
        hc,
        C,
        levels = 8,
        color = :black,
        linewidth = 0.5
    )

    # шкала
    Colorbar(
        fig[1, 2],
        cf,
        label = "Плотность, суток на ячейку"
    )

    return fig
end

# рисунок 2.8, поверхность

function fig_surface(years, Z, lim)

    fig = Figure(
        size = (800, 560),
        figure_padding = (95, 40, 60, 35)
    )

    ax = Axis3(fig[1, 1],
        xlabel = "Месяц",
        ylabel = "Год",
        zlabel = "Температура, °C",
        xticks = (1:12, MONTHS),
        yticks = (years[1]:2:years[end]),
        xticklabelsize = 10,
        elevation = π / 6
    )

    # поверхность
    sf = surface!(
        ax,
        1:12,
        years,
        Z,
        colormap = CMAP,
        colorrange = (-lim, lim)
    )

    # шкала
    Colorbar(
        fig[1, 2],
        sf,
        label = "Температура, °C"
    )

    return fig
end

# самый теплый и самый холодный месяц

function print_temperature_results(years, Z)

    # заменяем пропуски, чтобы не мешали
    Zmax = replace(Z, NaN => -Inf)
    Zmin = replace(Z, NaN => Inf)

    # ищем максимум и минимум
    max_idx = argmax(Zmax)
    min_idx = argmin(Zmin)

    println("\n====================================")
    println(" РЕЗУЛЬТАТЫ РАСЧЕТА ТЕМПЕРАТУРЫ")
    println("====================================")

    println("\nСамый теплый месяц:")
    println("Месяц: ", MONTHS[max_idx[1]])
    println("Год: ", years[max_idx[2]])
    println("Температура: ",
        round(Z[max_idx], digits = 2), " °C")

    println("\nСамый холодный месяц:")
    println("Месяц: ", MONTHS[min_idx[1]])
    println("Год: ", years[min_idx[2]])
    println("Температура: ",
        round(Z[min_idx], digits = 2), " °C")

    println("\n====================================")

end

# главная функция

function main()

    # папка для результатов
    mkpath(OUT_DIR)

    # данные
    df = load_data(DATA_FILE)

    println("Количество записей: ", nrow(df))

    # матрица
    years, Z = monthly_matrix(df)

    # проверяем, что данные есть
    valid_values = Z[.!isnan.(Z)]

    isempty(valid_values) && error("Нет данных для построения графиков")

    # диапазон для цветовой шкалы
    lim = ceil(maximum(abs, valid_values))

    # тепловая карта
    fig1 = fig_heatmap(years, Z, lim)

    save(
        joinpath(OUT_DIR, "heatmap_month_year.pdf"),
        fig1
    )

    display(fig1)

    # линии уровня
    fig2 = fig_contour(df)

    save(
        joinpath(OUT_DIR, "contour_temp_humidity.pdf"),
        fig2
    )

    display(fig2)

    # поверхность
    fig3 = fig_surface(years, Z, lim)

    save(
        joinpath(OUT_DIR, "surface_month_year.pdf"),
        fig3
    )

    display(fig3)

    # выводим числа для текста
    print_temperature_results(years, Z)

    println("\nВсе рисунки сохранены в папке:")
    println(OUT_DIR)

end

# запуск

main()
