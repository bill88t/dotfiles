#!/usr/bin/env python3
"""Build one native Dia XML diagram from a single explicit JSON spec."""
import json
import sys
import xml.etree.ElementTree as ET

NS = 'http://www.lysator.liu.se/~alla/dia/'
ET.register_namespace('dia', NS)

def tag(name):
    return '{%s}%s' % (NS, name)

def node(parent, tag_name, text=None, **attrs):
    e = ET.SubElement(parent, tag(tag_name), attrs)
    if text is not None:
        e.text = str(text)
    return e

def attr(parent, name):
    return ET.SubElement(parent, tag('attribute'), {'name': name})

def point(parent, name, x, y):
    a = attr(parent, name)
    node(a, 'point', val=f'{x:.4f},{y:.4f}')
    return a

def rect(parent, name, x1, y1, x2, y2):
    a = attr(parent, name)
    node(a, 'rectangle', val=f'{x1:.4f},{y1:.4f};{x2:.4f},{y2:.4f}')
    return a

def real(parent, name, value):
    a = attr(parent, name)
    node(a, 'real', val=str(value))
    return a

def boolean(parent, name, value):
    a = attr(parent, name)
    node(a, 'boolean', val='true' if value else 'false')
    return a

def enum(parent, name, value):
    a = attr(parent, name)
    node(a, 'enum', val=str(value))
    return a

def color(parent, name, value):
    a = attr(parent, name)
    node(a, 'color', val=value)
    return a

def dia_string(parent, name, value):
    a = attr(parent, name)
    s = node(a, 'string')
    s.text = '#' + value.replace('#', '') + '#'
    return a

def text_composite(parent, value, x, y, height=0.5, color_value='#18212aff', align=1):
    a = attr(parent, 'text')
    c = node(a, 'composite', type='text')
    dia_string(c, 'string', value)
    f = attr(c, 'font')
    node(f, 'font', family='sans', style='0', name='Helvetica')
    real(c, 'height', height)
    point(c, 'pos', x, y)
    color(c, 'color', color_value)
    enum(c, 'alignment', align)

def obj(layer, typ, version, oid):
    return ET.SubElement(layer, tag('object'), {'type': typ, 'version': str(version), 'id': oid})

def add_shape(layer, kind, oid, x, y, w, h, text, font=0.55, fill='#e8f0f7ff', border='#536b82ff'):
    if kind == 'terminal':
        typ, version = 'Flowchart - Terminal', 1
    elif kind == 'decision':
        typ, version = 'Flowchart - Diamond', 0
    elif kind == 'process':
        typ, version = 'Flowchart - Box', 0
    elif kind == 'ellipse':
        typ, version = 'Standard - Ellipse', 1
    elif kind == 'usecase':
        typ, version = 'UML - Usecase', 0
    elif kind == 'actor':
        typ, version = 'UML - Actor', 0
    elif kind == 'box':
        typ, version = 'Standard - Box', 0
    elif kind == 'boundary':
        typ, version = 'Standard - Box', 0
    else:
        raise ValueError('unknown Dia symbol kind: ' + kind)
    o = obj(layer, typ, version, oid)
    if kind == 'actor':
        point(o, 'obj_pos', x+w/2, y+h/2)
        rect(o, 'obj_bb', x-0.05, y-0.05, x+w+0.05, y+h+0.65)
    else:
        point(o, 'obj_pos', x, y)
        rect(o, 'obj_bb', x-0.05, y-0.05, x+w+0.05, y+h+0.05)
    a = attr(o, 'meta'); node(a, 'composite', type='dict')
    point(o, 'elem_corner', x, y)
    real(o, 'elem_width', w)
    real(o, 'elem_height', h)
    if kind in ('process', 'decision', 'terminal'):
        real(o, 'border_width', 0.07)
        color(o, 'border_color', border)
        color(o, 'inner_color', fill)
        boolean(o, 'show_background', True)
        real(o, 'padding', 0.14)
        text_composite(o, text, x+w/2, y+h/2+font*0.12, font, '#18212aff', 1)
        enum(o, 'text_fitting', 0)
        if kind == 'terminal':
            real(o, 'line_width', 0.07)
            color(o, 'line_colour', border)
            color(o, 'fill_colour', fill)
            a = attr(o, 'line_style'); node(a, 'enum', val='0'); node(a, 'real', val='1')
            boolean(o, 'flip_horizontal', False)
            boolean(o, 'flip_vertical', False)
            real(o, 'subscale', 1)
    elif kind == 'ellipse':
        real(o, 'line_width', 0.07)
        color(o, 'line_colour', border)
        color(o, 'fill_colour', fill)
        boolean(o, 'show_background', True)
        a = attr(o, 'line_style'); node(a, 'enum', val='0'); node(a, 'real', val='1')
        real(o, 'padding', 0.08)
        text_composite(o, text, x+w/2, y+h/2+font*0.12, font, '#18212aff', 1)
        enum(o, 'text_fitting', 0)
        boolean(o, 'flip_horizontal', False)
        boolean(o, 'flip_vertical', False)
        real(o, 'subscale', 1)
        color(o, 'inner_color', fill)
        color(o, 'border_color', border)
    elif kind == 'usecase':
        boolean(o, 'collaboration', False)
        boolean(o, 'text_outside', False)
        text_composite(o, text, x+w/2, y+h/2+font*0.12, font, '#18212aff', 1)
        real(o, 'line_width', 0.07)
        color(o, 'line_colour', border)
        color(o, 'fill_colour', fill)
    elif kind == 'actor':
        text_composite(o, text, x+w/2, y+h+0.25, font, '#18212aff', 1)
        real(o, 'line_width', 0.07)
        color(o, 'line_colour', border)
        color(o, 'fill_colour', '#ffffffff')
    elif kind in ('box', 'boundary'):
        real(o, 'border_width', 0.07)
        color(o, 'border_color', border)
        color(o, 'inner_color', fill)
        boolean(o, 'show_background', kind == 'box')
        real(o, 'padding', 0.1)
        text_composite(o, text, x+w/2, y+h/2+font*0.12, font, '#18212aff', 1)
    return o

def add_text(layer, oid, x, y, text, height=0.38, color_value='#536070ff', align=1, width=8):
    o = obj(layer, 'Standard - Text', 1, oid)
    point(o, 'obj_pos', x, y)
    rect(o, 'obj_bb', x-width/2, y-height*0.75, x+width/2, y+height*0.75)
    text_composite(o, text, x, y, height, color_value, align)
    enum(o, 'valign', 3)
    return o

def add_line(layer, oid, x1, y1, x2, y2, arrow=True, dashed=False, width=0.06, color_value='#536070ff'):
    o = obj(layer, 'Standard - Line', 0, oid)
    point(o, 'obj_pos', x1, y1)
    rect(o, 'obj_bb', min(x1,x2)-0.07, min(y1,y2)-0.07, max(x1,x2)+0.07, max(y1,y2)+0.07)
    a = attr(o, 'conn_endpoints')
    node(a, 'point', val=f'{x1:.4f},{y1:.4f}')
    node(a, 'point', val=f'{x2:.4f},{y2:.4f}')
    a = attr(o, 'numcp'); node(a, 'int', val='1')
    real(o, 'line_width', width)
    enum(o, 'end_arrow', 1 if arrow else 0)
    real(o, 'end_arrow_length', 0.34)
    real(o, 'end_arrow_width', 0.34)
    color(o, 'line_color', color_value)
    if dashed:
        a = attr(o, 'line_style'); node(a, 'enum', val='1'); node(a, 'real', val='1')
    return o

def main():
    spec_path, out_path = sys.argv[1:3]
    spec = json.load(open(spec_path, encoding='utf-8'))
    root = ET.Element(tag('diagram'))
    data = ET.SubElement(root, tag('diagramdata'))
    color(data, 'background', '#ffffffff')
    paper = attr(data, 'paper'); comp = node(paper, 'composite', type='paper')
    dia_string(comp, 'name', 'A3')
    for key in ('tmargin','bmargin','lmargin','rmargin'): real(comp, key, 0.5)
    boolean(comp, 'is_portrait', False)
    real(comp, 'scaling', 1)
    boolean(comp, 'fitto', True)
    a = attr(comp, 'fitwidth'); node(a, 'int', val='1')
    a = attr(comp, 'fitheight'); node(a, 'int', val='1')
    layer = ET.SubElement(root, tag('layer'), {'name': spec.get('layer', spec['code']), 'visible':'true','connectable':'true','active':'true'})
    for line in spec.get('lines', []):
        add_line(layer, line['id'], *line['xy'], arrow=line.get('arrow',True), dashed=line.get('dashed',False), width=line.get('width',0.06), color_value=line.get('color','#536070ff'))
    for shape in spec.get('shapes', []):
        add_shape(layer, shape['kind'], shape['id'], shape['x'], shape['y'], shape['w'], shape['h'], shape.get('text',''), shape.get('font',0.55), shape.get('fill','#e8f0f7ff'), shape.get('border','#536b82ff'))
    for text in spec.get('texts', []):
        add_text(layer, text['id'], text['x'], text['y'], text['text'], text.get('height',0.38), text.get('color','#536070ff'), text.get('align',1), text.get('width',8))
    add_text(layer, 'DiagramTitle', spec['width']/2, 0.55, spec['title'], 0.62, '#18212aff', 1, spec['width']-1)
    if spec.get('footer'):
        add_text(layer, 'Footer', spec['width']/2, spec['height']-0.35, spec['footer'], 0.30, '#536070ff', 1, spec['width']-1)
    ids = [item.get('id') for item in layer]
    if len(set(ids)) != len(ids):
        raise ValueError('Every object must have a unique ID, including DiagramTitle and Footer')
    with open(out_path, 'xb') as output:
        ET.ElementTree(root).write(output, encoding='utf-8', xml_declaration=True)

if __name__ == '__main__':
    main()
